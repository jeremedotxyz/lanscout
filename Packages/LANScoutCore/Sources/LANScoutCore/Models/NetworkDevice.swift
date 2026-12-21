import Foundation

/// Inventory record for one host observed on the local network.
public struct NetworkDevice: Identifiable, Codable, Sendable, Hashable {
    public var id: String
    public var ipv4: String?
    public var ipv6Addresses: [String]
    public var macAddress: String?
    public var vendor: String?
    public var hostname: String?
    public var displayName: String
    public var bonjourServices: [DiscoveredService]
    public var ssdp: SSDPDescription?
    public var openPorts: [UInt16]
    public var txtMetadata: [String: String]
    public var category: DeviceCategory
    public var firstSeen: Date
    public var lastSeen: Date
    public var isOnline: Bool
    public var sources: [DiscoverySource]
    public var notes: [String]

    public init(
        id: String,
        ipv4: String? = nil,
        ipv6Addresses: [String] = [],
        macAddress: String? = nil,
        vendor: String? = nil,
        hostname: String? = nil,
        displayName: String,
        bonjourServices: [DiscoveredService] = [],
        ssdp: SSDPDescription? = nil,
        openPorts: [UInt16] = [],
        txtMetadata: [String: String] = [:],
        category: DeviceCategory = .unknown,
        firstSeen: Date = Date(),
        lastSeen: Date = Date(),
        isOnline: Bool = true,
        sources: [DiscoverySource] = [],
        notes: [String] = []
    ) {
        self.id = id
        self.ipv4 = ipv4
        self.ipv6Addresses = ipv6Addresses
        self.macAddress = macAddress
        self.vendor = vendor
        self.hostname = hostname
        self.displayName = displayName
        self.bonjourServices = bonjourServices
        self.ssdp = ssdp
        self.openPorts = openPorts
        self.txtMetadata = txtMetadata
        self.category = category
        self.firstSeen = firstSeen
        self.lastSeen = lastSeen
        self.isOnline = isOnline
        self.sources = sources
        self.notes = notes
    }

    public var subtitle: String {
        var parts: [String] = []
        if let ipv4 { parts.append(ipv4) }
        if let vendor, !vendor.isEmpty { parts.append(vendor) }
        if let hostname, hostname != displayName { parts.append(hostname) }
        return parts.joined(separator: " · ")
    }
}
