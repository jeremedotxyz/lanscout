import Foundation

/// Active local interface used as the scan origin.
public struct LocalNetworkInterface: Codable, Sendable, Hashable, Identifiable {
    public var id: String { "\(name)-\(ipv4Address)" }
    public var name: String
    public var ipv4Address: String
    public var netmask: String
    public var cidrPrefix: Int
    public var cidrNotation: String
    public var ipv6Addresses: [String]
    public var isWiFiLikely: Bool

    public init(
        name: String,
        ipv4Address: String,
        netmask: String,
        cidrPrefix: Int,
        cidrNotation: String,
        ipv6Addresses: [String] = [],
        isWiFiLikely: Bool
    ) {
        self.name = name
        self.ipv4Address = ipv4Address
        self.netmask = netmask
        self.cidrPrefix = cidrPrefix
        self.cidrNotation = cidrNotation
        self.ipv6Addresses = ipv6Addresses
        self.isWiFiLikely = isWiFiLikely
    }
}
