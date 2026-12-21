import Foundation

public enum ScanPhase: String, Codable, Sendable, CaseIterable {
    case idle
    case detectingInterface
    case browsingBonjour
    case searchingSSDP
    case probingHosts
    case readingARP
    case resolvingNames
    case queryingController
    case classifying
    case finished
    case failed

    public var displayName: String {
        switch self {
        case .idle: return "Idle"
        case .detectingInterface: return "Detecting local interface"
        case .browsingBonjour: return "Browsing Bonjour services"
        case .searchingSSDP: return "Searching SSDP / UPnP"
        case .probingHosts: return "Probing hosts"
        case .readingARP: return "Reading ARP table"
        case .resolvingNames: return "Resolving hostnames"
        case .queryingController: return "Querying controller API"
        case .classifying: return "Classifying devices"
        case .finished: return "Scan complete"
        case .failed: return "Scan failed"
        }
    }
}

public struct ScanProgress: Codable, Sendable, Hashable {
    public var phase: ScanPhase
    public var completedUnits: Int
    public var totalUnits: Int
    public var message: String

    public init(
        phase: ScanPhase = .idle,
        completedUnits: Int = 0,
        totalUnits: Int = 0,
        message: String = ""
    ) {
        self.phase = phase
        self.completedUnits = completedUnits
        self.totalUnits = totalUnits
        self.message = message
    }

    public var fraction: Double {
        guard totalUnits > 0 else { return phase == .finished ? 1 : 0 }
        return min(1, Double(completedUnits) / Double(totalUnits))
    }
}
