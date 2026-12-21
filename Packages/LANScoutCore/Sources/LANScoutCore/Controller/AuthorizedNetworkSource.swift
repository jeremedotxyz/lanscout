import Foundation

/// Inventory pulled from an administrator-authorized controller or NAC API.
/// Use this on isolated campus networks where clients cannot see each other.
public protocol AuthorizedNetworkSource: Sendable {
    var displayName: String { get }
    func fetchInventory() async throws -> [ControllerInventoryRecord]
}

public struct ControllerInventoryRecord: Codable, Sendable, Hashable, Identifiable {
    public var id: String { macAddress ?? ipv4 ?? hostname ?? name ?? UUID().uuidString }
    public var ipv4: String?
    public var macAddress: String?
    public var hostname: String?
    public var name: String?
    public var vendor: String?
    public var extra: [String: String]

    public init(
        ipv4: String? = nil,
        macAddress: String? = nil,
        hostname: String? = nil,
        name: String? = nil,
        vendor: String? = nil,
        extra: [String: String] = [:]
    ) {
        self.ipv4 = ipv4
        self.macAddress = macAddress
        self.hostname = hostname
        self.name = name
        self.vendor = vendor
        self.extra = extra
    }
}

public struct ControllerFieldMapping: Codable, Sendable, Hashable {
    /// Dot path to the array of devices, e.g. `devices` or `data`. Empty means the root is an array.
    public var devicesPath: String
    public var ipKey: String
    public var macKey: String
    public var hostnameKey: String
    public var nameKey: String
    public var vendorKey: String

    public init(
        devicesPath: String = "devices",
        ipKey: String = "ip",
        macKey: String = "mac",
        hostnameKey: String = "hostname",
        nameKey: String = "name",
        vendorKey: String = "vendor"
    ) {
        self.devicesPath = devicesPath
        self.ipKey = ipKey
        self.macKey = macKey
        self.hostnameKey = hostnameKey
        self.nameKey = nameKey
        self.vendorKey = vendorKey
    }

    public static let generic = ControllerFieldMapping()

    /// Ubiquiti UniFi Network `stat/sta` client list.
    public static let unifiClients = ControllerFieldMapping(
        devicesPath: "data",
        ipKey: "ip",
        macKey: "mac",
        hostnameKey: "hostname",
        nameKey: "name",
        vendorKey: "oui"
    )

    /// Aruba Central / controller style client list.
    public static let arubaClients = ControllerFieldMapping(
        devicesPath: "clients",
        ipKey: "ip_address",
        macKey: "macaddr",
        hostnameKey: "hostname",
        nameKey: "name",
        vendorKey: "manufacturer"
    )
}

public struct AuthorizedControllerConfiguration: Codable, Sendable, Hashable {
    public var isEnabled: Bool
    public var displayName: String
    public var baseURL: String
    public var path: String
    public var authHeaderName: String
    public var authHeaderValue: String
    public var mapping: ControllerFieldMapping

    public init(
        isEnabled: Bool = false,
        displayName: String = "Campus controller",
        baseURL: String = "",
        path: String = "/devices",
        authHeaderName: String = "Authorization",
        authHeaderValue: String = "",
        mapping: ControllerFieldMapping = .generic
    ) {
        self.isEnabled = isEnabled
        self.displayName = displayName
        self.baseURL = baseURL
        self.path = path
        self.authHeaderName = authHeaderName
        self.authHeaderValue = authHeaderValue
        self.mapping = mapping
    }

    public var isConfigured: Bool {
        isEnabled && URL(string: baseURL) != nil && !baseURL.isEmpty
    }
}
