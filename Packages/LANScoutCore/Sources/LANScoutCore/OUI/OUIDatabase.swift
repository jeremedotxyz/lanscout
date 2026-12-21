import Foundation

/// Offline IEEE OUI lookup using a bundled consumer/networking prefix table.
public struct OUIDatabase: Sendable {
    public static let shared = OUIDatabase()

    private let prefixes: [String: String]

    public init(prefixes: [String: String]? = nil) {
        if let prefixes {
            self.prefixes = prefixes
        } else {
            self.prefixes = Self.loadBundledPrefixes()
        }
    }

    public var count: Int { prefixes.count }

    public func vendor(forMAC mac: String) -> String? {
        guard let prefix = MACAddress.ouiPrefix(mac) else { return nil }
        if MACAddress.isLocallyAdministered(mac) {
            return prefixes[prefix] ?? "Locally administered (randomized)"
        }
        return prefixes[prefix]
    }

    public func vendor(forPrefix prefix: String) -> String? {
        let key = prefix.replacingOccurrences(of: ":", with: "")
            .replacingOccurrences(of: "-", with: "")
            .uppercased()
        guard key.count >= 6 else { return nil }
        return prefixes[String(key.prefix(6))]
    }

    private static func loadBundledPrefixes() -> [String: String] {
        let bundles: [Bundle] = [Bundle.module, Bundle.main]
        for bundle in bundles {
            if let url = bundle.url(forResource: "oui-prefixes", withExtension: "json"),
               let data = try? Data(contentsOf: url),
               let decoded = try? JSONDecoder().decode([String: String].self, from: data) {
                return decoded
            }
        }
        return [:]
    }
}
