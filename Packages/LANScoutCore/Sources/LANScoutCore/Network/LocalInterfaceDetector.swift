import Foundation

#if canImport(Darwin)
import Darwin
#endif

public enum LocalInterfaceDetector: Sendable {
    /// Returns the preferred active IPv4 interface, favoring Wi-Fi (`en0` on Apple platforms).
    public static func detectPrimaryInterface() -> LocalNetworkInterface? {
        let interfaces = listIPv4Interfaces()
        if let wifi = interfaces.first(where: { $0.isWiFiLikely && $0.name == "en0" }) {
            return wifi
        }
        if let wifi = interfaces.first(where: \.isWiFiLikely) {
            return wifi
        }
        return interfaces.first
    }

    public static func listIPv4Interfaces() -> [LocalNetworkInterface] {
        var results: [LocalNetworkInterface] = []
        var ipv6ByName: [String: [String]] = [:]

        var ifaddrPointer: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&ifaddrPointer) == 0, let first = ifaddrPointer else {
            return []
        }
        defer { freeifaddrs(ifaddrPointer) }

        var pointer: UnsafeMutablePointer<ifaddrs>? = first
        while let current = pointer {
            defer { pointer = current.pointee.ifa_next }
            let flags = Int32(current.pointee.ifa_flags)
            guard (flags & IFF_UP) != 0, (flags & IFF_LOOPBACK) == 0 else { continue }
            guard let addr = current.pointee.ifa_addr else { continue }

            guard let namePointer = current.pointee.ifa_name else { continue }
            let name = decodeCStringPointer(namePointer)
            if shouldSkipInterface(named: name) { continue }

            let family = Int32(addr.pointee.sa_family)
            if family == AF_INET6 {
                if let ipv6 = ipv6String(from: addr) {
                    ipv6ByName[name, default: []].append(ipv6)
                }
                continue
            }
            guard family == AF_INET else { continue }
            guard let ipv4 = ipv4String(from: addr) else { continue }
            guard let netmaskAddr = current.pointee.ifa_netmask, let netmask = ipv4String(from: netmaskAddr) else {
                continue
            }
            guard let prefix = IPv4Subnet.prefixLength(fromNetmask: netmask) else { continue }
            guard let subnet = try? IPv4Subnet(address: ipv4, netmask: netmask) else { continue }

            results.append(
                LocalNetworkInterface(
                    name: name,
                    ipv4Address: ipv4,
                    netmask: netmask,
                    cidrPrefix: prefix,
                    cidrNotation: subnet.cidrNotation,
                    ipv6Addresses: [],
                    isWiFiLikely: isLikelyWiFi(name: name)
                )
            )
        }

        return results.map { iface in
            var copy = iface
            copy.ipv6Addresses = ipv6ByName[iface.name] ?? []
            return copy
        }
        .sorted { lhs, rhs in
            if lhs.isWiFiLikely != rhs.isWiFiLikely { return lhs.isWiFiLikely && !rhs.isWiFiLikely }
            return lhs.name < rhs.name
        }
    }

    private static func shouldSkipInterface(named name: String) -> Bool {
        let prefixes = ["lo", "awdl", "llw", "utun", "ipsec", "gif", "stf", "XHC", "ap", "anpi"]
        return prefixes.contains { name.hasPrefix($0) }
    }

    private static func isLikelyWiFi(name: String) -> Bool {
        // On iPhone/iPad, en0 is Wi-Fi. On Mac, en0 is commonly Wi-Fi as well.
        name == "en0" || name.hasPrefix("wlan")
    }

    private static func ipv4String(from addr: UnsafePointer<sockaddr>) -> String? {
        var hostname = [CChar](repeating: 0, count: Int(NI_MAXHOST))
        var mutable = addr.pointee
        let result = withUnsafePointer(to: &mutable) { pointer in
            pointer.withMemoryRebound(to: sockaddr.self, capacity: 1) { sockPtr in
                getnameinfo(
                    sockPtr,
                    socklen_t(MemoryLayout<sockaddr_in>.size),
                    &hostname,
                    socklen_t(hostname.count),
                    nil,
                    0,
                    NI_NUMERICHOST
                )
            }
        }
        guard result == 0 else { return nil }
        return decodeCString(hostname)
    }

    private static func ipv6String(from addr: UnsafePointer<sockaddr>) -> String? {
        var hostname = [CChar](repeating: 0, count: Int(NI_MAXHOST))
        var mutable = addr.pointee
        let result = withUnsafePointer(to: &mutable) { pointer in
            pointer.withMemoryRebound(to: sockaddr.self, capacity: 1) { sockPtr in
                getnameinfo(
                    sockPtr,
                    socklen_t(MemoryLayout<sockaddr_in6>.size),
                    &hostname,
                    socklen_t(hostname.count),
                    nil,
                    0,
                    NI_NUMERICHOST
                )
            }
        }
        guard result == 0 else { return nil }
        let value = decodeCString(hostname)
        // Drop scoped link-local noise from the primary summary; keep global/ULA.
        if value.hasPrefix("fe80:") { return value }
        return value
    }

    private static func decodeCStringPointer(_ pointer: UnsafePointer<CChar>) -> String {
        var bytes: [UInt8] = []
        var index = 0
        while index < Int(IFNAMSIZ) {
            let value = pointer[index]
            if value == 0 { break }
            bytes.append(UInt8(bitPattern: value))
            index += 1
        }
        return String(decoding: bytes, as: UTF8.self)
    }

    private static func decodeCString(_ buffer: [CChar]) -> String {
        let bytes = buffer.prefix { $0 != 0 }.map { UInt8(bitPattern: $0) }
        return String(decoding: bytes, as: UTF8.self)
    }
}
