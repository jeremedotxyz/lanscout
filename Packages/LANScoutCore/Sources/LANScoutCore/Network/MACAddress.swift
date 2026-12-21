import Foundation

public enum MACAddress: Sendable {
    /// Normalize a MAC to lowercase colon-separated form, or nil if invalid / incomplete.
    public static func normalize(_ raw: String) -> String? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        let lowered = trimmed.lowercased()
        if lowered == "(incomplete)" || lowered == "incomplete" || lowered.contains("incomplete") {
            return nil
        }

        let hex = lowered.filter { $0.isHexDigit }
        // Accept compact 12-hex, colon, hyphen, or Cisco dotted forms after stripping separators.
        if hex.count == 12 {
            return stride(from: 0, to: 12, by: 2).map { index in
                let start = hex.index(hex.startIndex, offsetBy: index)
                let end = hex.index(start, offsetBy: 2)
                return String(hex[start..<end])
            }.joined(separator: ":")
        }

        // BSD arp often omits leading zeros: 0:1:2:3:4:5
        let separators = CharacterSet(charactersIn: ":-.")
        let parts = lowered.components(separatedBy: separators).filter { !$0.isEmpty }
        if parts.count == 6, parts.allSatisfy({ $0.count <= 2 && $0.allSatisfy(\.isHexDigit) }) {
            return parts.map { part in
                part.count == 1 ? "0\(part)" : part
            }.joined(separator: ":")
        }
        return nil
    }

    /// IEEE OUI prefix as 6 uppercase hex digits.
    public static func ouiPrefix(_ mac: String) -> String? {
        guard let normalized = normalize(mac) else { return nil }
        let hex = normalized.replacingOccurrences(of: ":", with: "").uppercased()
        guard hex.count >= 6 else { return nil }
        return String(hex.prefix(6))
    }

    public static func isLocallyAdministered(_ mac: String) -> Bool {
        guard let prefix = ouiPrefix(mac), let value = UInt8(prefix.prefix(2), radix: 16) else {
            return false
        }
        return (value & 0x02) != 0
    }
}
