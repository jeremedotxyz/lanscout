import Foundation

/// Which legitimate discovery layer contributed a device record.
public enum DiscoverySource: String, Codable, Sendable, CaseIterable, Hashable {
    case bonjour
    case ssdp
    case tcpProbe
    case reverseDNS
    case ping
    case arp
    case controllerAPI
    case localInterface
}
