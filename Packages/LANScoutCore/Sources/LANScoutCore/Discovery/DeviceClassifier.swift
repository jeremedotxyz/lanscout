import Foundation

public struct DeviceClassificationInput: Sendable {
    public var hostname: String?
    public var vendor: String?
    public var macAddress: String?
    public var ipv4: String?
    public var gatewayIPv4: String?
    public var openPorts: [UInt16]
    public var services: [DiscoveredService]
    public var ssdp: SSDPDescription?
    public var txt: [String: String]

    public init(
        hostname: String? = nil,
        vendor: String? = nil,
        macAddress: String? = nil,
        ipv4: String? = nil,
        gatewayIPv4: String? = nil,
        openPorts: [UInt16] = [],
        services: [DiscoveredService] = [],
        ssdp: SSDPDescription? = nil,
        txt: [String: String] = [:]
    ) {
        self.hostname = hostname
        self.vendor = vendor
        self.macAddress = macAddress
        self.ipv4 = ipv4
        self.gatewayIPv4 = gatewayIPv4
        self.openPorts = openPorts
        self.services = services
        self.ssdp = ssdp
        self.txt = txt
    }
}

public enum DeviceClassifier: Sendable {
    public static func classify(_ input: DeviceClassificationInput) -> DeviceCategory {
        let types = Set(input.services.map { normalizeServiceType($0.type) })
        let txt = mergedTXT(input)
        let model = (txt["model"] ?? txt["am"] ?? txt["md"] ?? "").lowercased()
        let host = (input.hostname ?? "").lowercased()
        let vendor = (input.vendor ?? input.ssdp?.manufacturer ?? "").lowercased()
        let friendly = (input.ssdp?.friendlyName ?? "").lowercased()
        let deviceType = (input.ssdp?.deviceType ?? "").lowercased()
        let haystack = [model, host, vendor, friendly, deviceType, txt.values.joined(separator: " ")].joined(separator: " ")

        if isPrinter(types: types, ports: input.openPorts, haystack: haystack) {
            return .printer
        }
        if isRouter(input: input, types: types, haystack: haystack, deviceType: deviceType) {
            return .routerOrAP
        }
        if isAppleTVOrHomePod(types: types, model: model, haystack: haystack) {
            return .appleTVOrHomePod
        }
        if isIPhoneOrIPad(types: types, ports: input.openPorts, model: model, haystack: haystack) {
            return .iPhoneOrIPad
        }
        if isMac(types: types, ports: input.openPorts, model: model, haystack: haystack, vendor: vendor) {
            return .mac
        }
        if isSmartTV(types: types, haystack: haystack, vendor: vendor) {
            return .smartTVOrStreaming
        }
        if isSpeakerOrHome(types: types, haystack: haystack, vendor: vendor) {
            return .smartHomeOrSpeaker
        }
        if isPhone(haystack: haystack, vendor: vendor) {
            return .androidOrPhone
        }
        if isComputer(types: types, ports: input.openPorts, haystack: haystack, vendor: vendor) {
            return .windowsOrLinuxPC
        }
        return .unknown
    }

    public static func preferredDisplayName(
        hostname: String?,
        ssdpName: String?,
        bonjourName: String?,
        ipv4: String?,
        mac: String?
    ) -> String {
        if let ssdpName, !ssdpName.isEmpty { return ssdpName }
        if let bonjourName, !bonjourName.isEmpty { return bonjourName }
        if let hostname, !hostname.isEmpty { return hostname }
        if let ipv4 { return ipv4 }
        if let mac { return mac }
        return "Unknown device"
    }

    private static func mergedTXT(_ input: DeviceClassificationInput) -> [String: String] {
        var txt = input.txt
        for service in input.services {
            for (key, value) in service.txt where txt[key] == nil {
                txt[key] = value
            }
        }
        return txt
    }

    private static func normalizeServiceType(_ type: String) -> String {
        type.lowercased().trimmingCharacters(in: CharacterSet(charactersIn: "."))
    }

    private static func isPrinter(types: Set<String>, ports: [UInt16], haystack: String) -> Bool {
        if types.contains("_ipp._tcp") || types.contains("_printer._tcp") || types.contains("_pdl-datastream._tcp") {
            return true
        }
        if ports.contains(631) { return true }
        let printers = ["printer", "laserjet", "officejet", "deskjet", "pixma", "brother", "epson"]
        return printers.contains { haystack.contains($0) }
    }

    private static func isRouter(
        input: DeviceClassificationInput,
        types: Set<String>,
        haystack: String,
        deviceType: String
    ) -> Bool {
        if deviceType.contains("internetgatewaydevice") || deviceType.contains("wandevice") {
            return true
        }
        let routerVendors = ["ubiquiti", "aruba", "cisco", "netgear", "tp-link", "mikrotik", "eero", "ruckus"]
        let looksLikeRouterName = ["router", "gateway", "access point", "unifi", "orbi", "eero"].contains { haystack.contains($0) }
        if looksLikeRouterName { return true }
        if let ip = input.ipv4, let gateway = input.gatewayIPv4, ip == gateway {
            return true
        }
        if let ip = input.ipv4, ip.hasSuffix(".1"), routerVendors.contains(where: { haystack.contains($0) }) {
            return true
        }
        _ = types
        return false
    }

    private static func isAppleTVOrHomePod(types: Set<String>, model: String, haystack: String) -> Bool {
        if model.contains("appletv") || model.contains("audioaccessory") || haystack.contains("homepod") || haystack.contains("apple tv") {
            return true
        }
        if types.contains("_mediaremotetv._tcp") { return true }
        if (types.contains("_airplay._tcp") || types.contains("_raop._tcp")) && (haystack.contains("appletv") || haystack.contains("homepod")) {
            return true
        }
        return false
    }

    private static func isIPhoneOrIPad(types: Set<String>, ports: [UInt16], model: String, haystack: String) -> Bool {
        if ports.contains(62078) { return true }
        if types.contains("_apple-mobdev2._tcp") { return true }
        if model.contains("iphone") || model.contains("ipad") { return true }
        if haystack.contains("iphone") || haystack.contains("ipad") { return true }
        if types.contains("_companion-link._tcp") && (model.contains("iphone") || model.contains("ipad") || haystack.contains("iphone") || haystack.contains("ipad")) {
            return true
        }
        return false
    }

    private static func isMac(types: Set<String>, ports: [UInt16], model: String, haystack: String, vendor: String) -> Bool {
        if ports.contains(548) { return true }
        if types.contains("_workstation._tcp") && vendor.contains("apple") { return true }
        let macTokens = ["macbook", "imac", "mac mini", "macmini", "mac pro", "macpro", "mac studio", "macstudio"]
        if macTokens.contains(where: { model.contains($0) || haystack.contains($0) }) { return true }
        if model.hasPrefix("mac") { return true }
        return false
    }

    private static func isSmartTV(types: Set<String>, haystack: String, vendor: String) -> Bool {
        if types.contains("_googlecast._tcp") { return true }
        let tokens = ["roku", "chromecast", "fire tv", "firetv", "smart tv", "bravia", "vizio", "appletv"]
        if tokens.contains(where: { haystack.contains($0) }) { return true }
        let tvVendors = ["roku", "vizio", "tcl", "hisense"]
        return tvVendors.contains { vendor.contains($0) }
    }

    private static func isSpeakerOrHome(types: Set<String>, haystack: String, vendor: String) -> Bool {
        if types.contains("_hap._tcp") || types.contains("_homekit._tcp") || types.contains("_spotify-connect._tcp") {
            return true
        }
        let tokens = ["sonos", "homepod", "echo", "nest", "hue", "speaker"]
        if tokens.contains(where: { haystack.contains($0) }) { return true }
        let vendors = ["sonos", "espressif", "tuya", "signify", "nest"]
        return vendors.contains { vendor.contains($0) }
    }

    private static func isPhone(haystack: String, vendor: String) -> Bool {
        let tokens = ["android", "pixel", "galaxy", "oneplus", "xiaomi"]
        if tokens.contains(where: { haystack.contains($0) }) { return true }
        let vendors = ["samsung", "xiaomi", "huawei", "oneplus", "oppo", "vivo"]
        return vendors.contains { vendor.contains($0) } && (haystack.contains("phone") || haystack.contains("galaxy") || haystack.contains("pixel"))
    }

    private static func isComputer(types: Set<String>, ports: [UInt16], haystack: String, vendor: String) -> Bool {
        if types.contains("_smb._tcp") || types.contains("_rdlink._tcp") || types.contains("_ssh._tcp") {
            return true
        }
        if ports.contains(445) || ports.contains(22) { return true }
        let vendors = ["dell", "lenovo", "hp", "intel", "microsoft", "asus"]
        if vendors.contains(where: { vendor.contains($0) }) { return true }
        return haystack.contains("windows") || haystack.contains("ubuntu") || haystack.contains("linux")
    }
}
