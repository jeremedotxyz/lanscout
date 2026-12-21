import Foundation

public enum IPv4SubnetError: Error, Equatable, Sendable {
    case invalidAddress
    case invalidNetmask
    case prefixOutOfRange
}

/// IPv4 subnet math used to enumerate a safe host range for probing.
public struct IPv4Subnet: Sendable, Hashable {
    public let address: UInt32
    public let prefixLength: Int
    public let netmask: UInt32

    public init(address: String, netmask: String) throws {
        guard let addr = Self.parseIPv4(address) else { throw IPv4SubnetError.invalidAddress }
        guard let mask = Self.parseIPv4(netmask) else { throw IPv4SubnetError.invalidNetmask }
        let prefix = Self.prefixLength(fromNetmask: mask)
        guard let prefix else { throw IPv4SubnetError.invalidNetmask }
        self.address = addr
        self.netmask = mask
        self.prefixLength = prefix
    }

    public init(address: String, prefixLength: Int) throws {
        guard let addr = Self.parseIPv4(address) else { throw IPv4SubnetError.invalidAddress }
        guard (0...32).contains(prefixLength) else { throw IPv4SubnetError.prefixOutOfRange }
        self.address = addr
        self.prefixLength = prefixLength
        self.netmask = prefixLength == 0 ? 0 : UInt32.max << (32 - prefixLength)
    }

    public var networkAddress: UInt32 { address & netmask }
    public var broadcastAddress: UInt32 { networkAddress | ~netmask }

    public var cidrNotation: String {
        "\(Self.stringify(networkAddress))/\(prefixLength)"
    }

    public var addressString: String { Self.stringify(address) }
    public var netmaskString: String { Self.stringify(netmask) }

    /// Host addresses to probe. Networks larger than /24 are limited to the /24
    /// that contains the local address so a scan cannot explode across a campus supernet.
    public func enumerableHostAddresses(maxHosts: Int = 1024) -> [String] {
        let effective: IPv4Subnet
        if prefixLength < 24 {
            effective = (try? IPv4Subnet(address: addressString, prefixLength: 24)) ?? self
        } else {
            effective = self
        }

        if effective.prefixLength >= 31 {
            // /31 and /32 have no traditional host range; still report the local address.
            return [effective.addressString]
        }

        let start = effective.networkAddress &+ 1
        let end = effective.broadcastAddress &- 1
        guard end >= start else { return [] }

        let count = Int(end - start + 1)
        let limit = min(count, maxHosts)
        var hosts: [String] = []
        hosts.reserveCapacity(limit)
        for offset in 0..<limit {
            hosts.append(Self.stringify(start &+ UInt32(offset)))
        }
        return hosts
    }

    public static func parseIPv4(_ string: String) -> UInt32? {
        let parts = string.split(separator: ".", omittingEmptySubsequences: false)
        guard parts.count == 4 else { return nil }
        var value: UInt32 = 0
        for part in parts {
            guard let octet = UInt32(part), octet <= 255 else { return nil }
            value = (value << 8) | octet
        }
        return value
    }

    public static func stringify(_ value: UInt32) -> String {
        let a = (value >> 24) & 0xFF
        let b = (value >> 16) & 0xFF
        let c = (value >> 8) & 0xFF
        let d = value & 0xFF
        return "\(a).\(b).\(c).\(d)"
    }

    public static func prefixLength(fromNetmask mask: UInt32) -> Int? {
        if mask == 0 { return 0 }
        var seenZero = false
        var prefix = 0
        for bit in (0..<32).reversed() {
            let isOne = ((mask >> bit) & 1) == 1
            if isOne {
                if seenZero { return nil }
                prefix += 1
            } else {
                seenZero = true
            }
        }
        return prefix
    }

    public static func prefixLength(fromNetmask string: String) -> Int? {
        guard let mask = parseIPv4(string) else { return nil }
        return prefixLength(fromNetmask: mask)
    }
}
