import Foundation

/// High-level device class inferred from Bonjour, SSDP, ports, vendor, and hostname.
public enum DeviceCategory: String, Codable, Sendable, CaseIterable, Identifiable, Hashable {
    case iPhoneOrIPad
    case mac
    case appleTVOrHomePod
    case androidOrPhone
    case windowsOrLinuxPC
    case printer
    case smartTVOrStreaming
    case smartHomeOrSpeaker
    case routerOrAP
    case unknown

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .iPhoneOrIPad: return "iPhone / iPad"
        case .mac: return "Mac"
        case .appleTVOrHomePod: return "Apple TV / HomePod"
        case .androidOrPhone: return "Android / Phone"
        case .windowsOrLinuxPC: return "Windows / Linux PC"
        case .printer: return "Printer"
        case .smartTVOrStreaming: return "Smart TV / Streaming"
        case .smartHomeOrSpeaker: return "Smart Home / Speaker"
        case .routerOrAP: return "Router / AP"
        case .unknown: return "Unknown"
        }
    }

    /// SF Symbol name for list and detail UI.
    public var symbolName: String {
        switch self {
        case .iPhoneOrIPad: return "iphone"
        case .mac: return "laptopcomputer"
        case .appleTVOrHomePod: return "appletv"
        case .androidOrPhone: return "smartphone"
        case .windowsOrLinuxPC: return "pc"
        case .printer: return "printer"
        case .smartTVOrStreaming: return "tv"
        case .smartHomeOrSpeaker: return "hifispeaker"
        case .routerOrAP: return "wifi.router"
        case .unknown: return "questionmark.circle"
        }
    }
}
