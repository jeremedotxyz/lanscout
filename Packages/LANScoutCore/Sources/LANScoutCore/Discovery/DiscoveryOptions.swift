import Foundation

public struct DiscoveryOptions: Sendable {
    public var bonjourDuration: TimeInterval
    public var ssdpDuration: TimeInterval
    public var portTimeout: TimeInterval
    public var maxConcurrentHosts: Int
    public var enablePingSweep: Bool
    public var enableARPTable: Bool
    public var enableBonjour: Bool
    public var enableSSDP: Bool
    public var enablePortProbe: Bool
    public var enableReverseDNS: Bool
    public var controller: AuthorizedControllerConfiguration?

    public init(
        bonjourDuration: TimeInterval = 6,
        ssdpDuration: TimeInterval = 3.5,
        portTimeout: TimeInterval = 0.35,
        maxConcurrentHosts: Int = 24,
        enablePingSweep: Bool = false,
        enableARPTable: Bool = false,
        enableBonjour: Bool = true,
        enableSSDP: Bool = true,
        enablePortProbe: Bool = true,
        enableReverseDNS: Bool = true,
        controller: AuthorizedControllerConfiguration? = nil
    ) {
        self.bonjourDuration = bonjourDuration
        self.ssdpDuration = ssdpDuration
        self.portTimeout = portTimeout
        self.maxConcurrentHosts = maxConcurrentHosts
        self.enablePingSweep = enablePingSweep
        self.enableARPTable = enableARPTable
        self.enableBonjour = enableBonjour
        self.enableSSDP = enableSSDP
        self.enablePortProbe = enablePortProbe
        self.enableReverseDNS = enableReverseDNS
        self.controller = controller
    }

    public static var iOS: DiscoveryOptions {
        DiscoveryOptions(enablePingSweep: false, enableARPTable: false)
    }

    public static var macOS: DiscoveryOptions {
        DiscoveryOptions(enablePingSweep: true, enableARPTable: true)
    }
}

public struct DiscoverySnapshot: Sendable {
    public var interface: LocalNetworkInterface?
    public var devices: [NetworkDevice]
    public var progress: ScanProgress
    public var warnings: [String]

    public init(
        interface: LocalNetworkInterface? = nil,
        devices: [NetworkDevice] = [],
        progress: ScanProgress = ScanProgress(),
        warnings: [String] = []
    ) {
        self.interface = interface
        self.devices = devices
        self.progress = progress
        self.warnings = warnings
    }
}
