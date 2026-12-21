import Foundation

/// A Bonjour/mDNS service advertised by a host.
public struct DiscoveredService: Codable, Sendable, Hashable, Identifiable {
    public var id: String { "\(type)|\(name)|\(domain)" }
    public var name: String
    public var type: String
    public var domain: String
    public var hostname: String?
    public var port: UInt16?
    public var txt: [String: String]
    public var ipv4Addresses: [String]
    public var ipv6Addresses: [String]

    public init(
        name: String,
        type: String,
        domain: String = "local.",
        hostname: String? = nil,
        port: UInt16? = nil,
        txt: [String: String] = [:],
        ipv4Addresses: [String] = [],
        ipv6Addresses: [String] = []
    ) {
        self.name = name
        self.type = type
        self.domain = domain
        self.hostname = hostname
        self.port = port
        self.txt = txt
        self.ipv4Addresses = ipv4Addresses
        self.ipv6Addresses = ipv6Addresses
    }
}
