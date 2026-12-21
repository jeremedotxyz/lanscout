import Foundation

/// Coordinates OS-permitted discovery layers and merges them into a device inventory.
public actor DiscoveryEngine {
    private var previous: [String: NetworkDevice] = [:]
    private let oui: OUIDatabase

    public init(oui: OUIDatabase = .shared) {
        self.oui = oui
    }

    public func scan(
        options: DiscoveryOptions,
        progress: (@Sendable (ScanProgress) -> Void)? = nil
    ) async -> DiscoverySnapshot {
        var warnings: [String] = []
        progress?(ScanProgress(phase: .detectingInterface, message: "Looking up the active IPv4 interface"))

        guard let iface = LocalInterfaceDetector.detectPrimaryInterface() else {
            let failed = ScanProgress(phase: .failed, message: "No active IPv4 interface found")
            progress?(failed)
            return DiscoverySnapshot(progress: failed, warnings: ["Connect to Wi-Fi and try again."])
        }

        let subnet = try? IPv4Subnet(address: iface.ipv4Address, netmask: iface.netmask)
        let hosts = subnet?.enumerableHostAddresses() ?? []
        if let subnet, subnet.prefixLength < 24 {
            warnings.append("Subnet \(subnet.cidrNotation) is larger than /24; probing is limited to the local /24.")
        }

        async let bonjourTask: [DiscoveredService] = {
            guard options.enableBonjour else { return [] }
            progress?(ScanProgress(phase: .browsingBonjour, message: "Browsing Bonjour service types"))
            return await BonjourBrowser().browse(duration: options.bonjourDuration)
        }()

        async let ssdpTask: [(ipv4: String, description: SSDPDescription)] = {
            guard options.enableSSDP else { return [] }
            progress?(ScanProgress(phase: .searchingSSDP, message: "Sending SSDP M-SEARCH"))
            return await SSDPDiscovery().search(duration: options.ssdpDuration)
        }()

        async let controllerTask: [ControllerInventoryRecord] = {
            guard let config = options.controller, config.isConfigured else { return [] }
            progress?(ScanProgress(phase: .queryingController, message: "Fetching authorized controller inventory"))
            do {
                return try await GenericRESTControllerClient(configuration: config).fetchInventory()
            } catch {
                return []
            }
        }()

        let bonjour = await bonjourTask
        let ssdp = await ssdpTask
        let controllerRecords = await controllerTask
        if let config = options.controller, config.isConfigured, controllerRecords.isEmpty {
            warnings.append("Controller API returned no devices or could not be reached.")
        }

        var pingAlive: Set<String> = []
        var arpEntries: [ARPEntry] = []
        #if os(macOS)
        if options.enablePingSweep {
            progress?(ScanProgress(phase: .probingHosts, completedUnits: 0, totalUnits: hosts.count, message: "Ping sweep"))
            pingAlive = await MacNetworkIntrospection.pingSweep(hosts: hosts)
        }
        if options.enableARPTable {
            progress?(ScanProgress(phase: .readingARP, message: "Reading the system ARP table"))
            arpEntries = MacNetworkIntrospection.readARPTable()
        }
        #else
        if options.enablePingSweep || options.enableARPTable {
            warnings.append("Ping sweep and ARP table reads are available on macOS only.")
        }
        #endif

        var openPortsByHost: [String: [UInt16]] = [:]
        if options.enablePortProbe {
            progress?(ScanProgress(phase: .probingHosts, completedUnits: 0, totalUnits: hosts.count, message: "TCP reachability probe"))
            openPortsByHost = await probeHosts(hosts, timeout: options.portTimeout, concurrency: options.maxConcurrentHosts, progress: progress)
        }

        var builder = InventoryBuilder(oui: oui, localInterface: iface, previous: previous)

        builder.ingestLocalInterface(iface)
        builder.ingestBonjour(bonjour)
        builder.ingestSSDP(ssdp)
        builder.ingestPorts(openPortsByHost)
        builder.ingestPing(pingAlive)
        builder.ingestARP(arpEntries)
        builder.ingestController(controllerRecords)

        if options.enableReverseDNS {
            let candidates = builder.ipv4AddressesNeedingNames()
            progress?(ScanProgress(phase: .resolvingNames, completedUnits: 0, totalUnits: candidates.count, message: "Reverse DNS"))
            var resolved: [String: String] = [:]
            await withTaskGroup(of: (String, String?).self) { group in
                for ip in candidates {
                    group.addTask {
                        (ip, await ReverseDNSResolver.hostname(forIPv4: ip))
                    }
                }
                var done = 0
                for await (ip, name) in group {
                    done += 1
                    if let name { resolved[ip] = name }
                    progress?(ScanProgress(phase: .resolvingNames, completedUnits: done, totalUnits: candidates.count, message: "Reverse DNS"))
                }
            }
            builder.ingestReverseDNS(resolved)
        }

        progress?(ScanProgress(phase: .classifying, message: "Classifying devices"))
        var devices = builder.finalize(gatewayGuess: guessGateway(iface: iface, hosts: hosts))

        let seenIDs = Set(devices.map(\.id))
        let now = Date()
        for (id, old) in previous where !seenIDs.contains(id) {
            var offline = old
            offline.isOnline = false
            offline.lastSeen = old.lastSeen
            devices.append(offline)
        }
        devices.sort { lhs, rhs in
            if lhs.isOnline != rhs.isOnline { return lhs.isOnline && !rhs.isOnline }
            return (lhs.ipv4 ?? lhs.displayName) < (rhs.ipv4 ?? rhs.displayName)
        }

        previous = Dictionary(uniqueKeysWithValues: devices.map { ($0.id, $0) })
        _ = now

        let finished = ScanProgress(phase: .finished, completedUnits: devices.filter(\.isOnline).count, totalUnits: devices.count, message: "Scan complete")
        progress?(finished)
        return DiscoverySnapshot(interface: iface, devices: devices, progress: finished, warnings: warnings)
    }

    private func probeHosts(
        _ hosts: [String],
        timeout: TimeInterval,
        concurrency: Int,
        progress: (@Sendable (ScanProgress) -> Void)?
    ) async -> [String: [UInt16]] {
        await withTaskGroup(of: (String, [UInt16]).self) { group in
            var iterator = hosts.makeIterator()
            var inFlight = 0
            var completed = 0
            var result: [String: [UInt16]] = [:]

            func enqueue() {
                while inFlight < concurrency, let host = iterator.next() {
                    inFlight += 1
                    group.addTask {
                        let ports = await TCPPortProbe.openPorts(host: host, timeout: timeout)
                        return (host, ports)
                    }
                }
            }

            enqueue()
            for await (host, ports) in group {
                inFlight -= 1
                completed += 1
                if !ports.isEmpty {
                    result[host] = ports
                }
                progress?(ScanProgress(phase: .probingHosts, completedUnits: completed, totalUnits: hosts.count, message: "Probed \(host)"))
                enqueue()
            }
            return result
        }
    }

    private func guessGateway(iface: LocalNetworkInterface, hosts: [String]) -> String? {
        let prefix = iface.ipv4Address.split(separator: ".").dropLast().joined(separator: ".")
        let candidate = "\(prefix).1"
        if hosts.contains(candidate) { return candidate }
        return hosts.first
    }
}

private struct InventoryBuilder {
    let oui: OUIDatabase
    let localInterface: LocalNetworkInterface
    let previous: [String: NetworkDevice]
    var records: [String: NetworkDevice] = [:]

    mutating func ingestLocalInterface(_ iface: LocalNetworkInterface) {
        upsert(
            ipv4: iface.ipv4Address,
            mac: nil,
            hostname: ProcessInfo.processInfo.hostName,
            displayHint: ProcessInfo.processInfo.hostName,
            source: .localInterface
        ) { device in
            device.ipv6Addresses = iface.ipv6Addresses
            device.notes.append("This \(iface.isWiFiLikely ? "Wi-Fi" : "local") interface")
        }
    }

    mutating func ingestBonjour(_ services: [DiscoveredService]) {
        for service in services {
            let ip = service.ipv4Addresses.first
            let hint = service.txt["fn"] ?? service.txt["md"] ?? service.name
            upsert(ipv4: ip, mac: nil, hostname: service.hostname, displayHint: hint, source: .bonjour) { device in
                if !device.bonjourServices.contains(where: { $0.id == service.id }) {
                    device.bonjourServices.append(service)
                }
                for (key, value) in service.txt {
                    device.txtMetadata[key] = value
                }
                for v6 in service.ipv6Addresses where !device.ipv6Addresses.contains(v6) {
                    device.ipv6Addresses.append(v6)
                }
            }
        }
    }

    mutating func ingestSSDP(_ items: [(ipv4: String, description: SSDPDescription)]) {
        for item in items {
            upsert(ipv4: item.ipv4, mac: nil, hostname: nil, displayHint: item.description.friendlyName, source: .ssdp) { device in
                device.ssdp = item.description
                if device.vendor == nil {
                    device.vendor = item.description.manufacturer
                }
            }
        }
    }

    mutating func ingestPorts(_ ports: [String: [UInt16]]) {
        for (ip, open) in ports {
            upsert(ipv4: ip, mac: nil, hostname: nil, displayHint: ip, source: .tcpProbe) { device in
                device.openPorts = Array(Set(device.openPorts + open)).sorted()
            }
        }
    }

    mutating func ingestPing(_ alive: Set<String>) {
        for ip in alive {
            upsert(ipv4: ip, mac: nil, hostname: nil, displayHint: ip, source: .ping) { _ in }
        }
    }

    mutating func ingestARP(_ entries: [ARPEntry]) {
        for entry in entries {
            let resolvedVendor = oui.vendor(forMAC: entry.macAddress)
            upsert(ipv4: entry.ipv4, mac: entry.macAddress, hostname: entry.hostname, displayHint: entry.hostname ?? entry.ipv4, source: .arp) { device in
                device.macAddress = entry.macAddress
                if device.vendor == nil {
                    device.vendor = resolvedVendor
                }
            }
        }
    }

    mutating func ingestController(_ records: [ControllerInventoryRecord]) {
        for record in records {
            let resolvedVendor: String?
            if let mac = record.macAddress {
                resolvedVendor = record.vendor ?? oui.vendor(forMAC: mac)
            } else {
                resolvedVendor = record.vendor
            }
            upsert(
                ipv4: record.ipv4,
                mac: record.macAddress,
                hostname: record.hostname,
                displayHint: record.name ?? record.hostname ?? record.ipv4,
                source: .controllerAPI
            ) { device in
                if let mac = record.macAddress {
                    device.macAddress = mac
                }
                if device.vendor == nil {
                    device.vendor = resolvedVendor
                }
                if let name = record.name, device.displayName == device.ipv4 || device.displayName.hasPrefix("Unknown") {
                    device.displayName = name
                }
            }
        }
    }

    mutating func ingestReverseDNS(_ names: [String: String]) {
        for (ip, name) in names {
            upsert(ipv4: ip, mac: nil, hostname: name, displayHint: name, source: .reverseDNS) { device in
                device.hostname = name
            }
        }
    }

    func ipv4AddressesNeedingNames() -> [String] {
        records.values.compactMap { device in
            guard let ip = device.ipv4, device.hostname == nil else { return nil }
            return ip
        }
    }

    mutating func finalize(gatewayGuess: String?) -> [NetworkDevice] {
        records.values.map { device in
            var copy = device
            if copy.vendor == nil, let mac = copy.macAddress {
                copy.vendor = oui.vendor(forMAC: mac)
            }
            copy.displayName = DeviceClassifier.preferredDisplayName(
                hostname: copy.hostname,
                ssdpName: copy.ssdp?.friendlyName,
                bonjourName: copy.bonjourServices.first?.name,
                ipv4: copy.ipv4,
                mac: copy.macAddress
            )
            copy.category = DeviceClassifier.classify(
                DeviceClassificationInput(
                    hostname: copy.hostname,
                    vendor: copy.vendor,
                    macAddress: copy.macAddress,
                    ipv4: copy.ipv4,
                    gatewayIPv4: gatewayGuess,
                    openPorts: copy.openPorts,
                    services: copy.bonjourServices,
                    ssdp: copy.ssdp,
                    txt: copy.txtMetadata
                )
            )
            copy.isOnline = true
            copy.lastSeen = Date()
            if let old = previous[copy.id] {
                copy.firstSeen = old.firstSeen
            }
            copy.sources = Array(Set(copy.sources)).sorted { $0.rawValue < $1.rawValue }
            return copy
        }
    }

    private mutating func upsert(
        ipv4: String?,
        mac: String?,
        hostname: String?,
        displayHint: String?,
        source: DiscoverySource,
        update: (inout NetworkDevice) -> Void
    ) {
        let cleanIPv4 = ipv4.map(IPAddressSanitizer.stripScope)
        let key = identity(ipv4: cleanIPv4, mac: mac, hostname: hostname, displayHint: displayHint)
        let existing = records[key] ?? records.values.first(where: { candidate in
            if let cleanIPv4, candidate.ipv4 == cleanIPv4 { return true }
            if let mac, candidate.macAddress == mac { return true }
            if let hostname, let existingHost = candidate.hostname, existingHost.caseInsensitiveCompare(hostname) == .orderedSame {
                return true
            }
            return false
        })
        if let existing, existing.id != key {
            records.removeValue(forKey: existing.id)
        }
        var device = existing ?? NetworkDevice(
            id: key,
            ipv4: cleanIPv4,
            macAddress: mac,
            hostname: hostname,
            displayName: displayHint ?? cleanIPv4 ?? mac ?? "Unknown device"
        )

        if device.ipv4 == nil { device.ipv4 = cleanIPv4 }
        if device.macAddress == nil { device.macAddress = mac }
        if device.hostname == nil { device.hostname = hostname }
        if !device.sources.contains(source) { device.sources.append(source) }
        update(&device)
        if let current = device.ipv4 {
            device.ipv4 = IPAddressSanitizer.stripScope(current)
        }

        // Re-key if we learned a stronger identity.
        let newKey = identity(ipv4: device.ipv4, mac: device.macAddress, hostname: device.hostname, displayHint: device.displayName)
        if newKey != device.id {
            records.removeValue(forKey: device.id)
            device.id = newKey
        }
        records[device.id] = device
        if key != device.id {
            records.removeValue(forKey: key)
        }
    }

    private func identity(ipv4: String?, mac: String?, hostname: String?, displayHint: String?) -> String {
        if let mac, let normalized = MACAddress.normalize(mac) { return "mac:\(normalized)" }
        if let ipv4 { return "ip:\(ipv4)" }
        if let hostname, !hostname.isEmpty { return "host:\(hostname.lowercased())" }
        if let displayHint, !displayHint.isEmpty { return "name:\(displayHint.lowercased())" }
        return "unknown:\(UUID().uuidString)"
    }
}
