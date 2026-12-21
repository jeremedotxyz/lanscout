import Foundation

public struct SSDPMessage: Sendable, Hashable {
    public var statusLine: String
    public var headers: [String: String]
    public var sourceIPv4: String?

    public var location: String? { headers["location"] }
    public var server: String? { headers["server"] }
    public var searchTarget: String? { headers["st"] ?? headers["nt"] }
    public var usn: String? { headers["usn"] }
}

public enum SSDPMessageParser: Sendable {
    public static func parse(_ raw: String, sourceIPv4: String? = nil) -> SSDPMessage? {
        let normalized = raw.replacingOccurrences(of: "\r\n", with: "\n")
        let lines = normalized.split(separator: "\n", omittingEmptySubsequences: false).map(String.init)
        guard let status = lines.first, !status.isEmpty else { return nil }
        var headers: [String: String] = [:]
        for line in lines.dropFirst() {
            if line.trimmingCharacters(in: .whitespaces).isEmpty { break }
            guard let colon = line.firstIndex(of: ":") else { continue }
            let key = line[..<colon].trimmingCharacters(in: .whitespaces).lowercased()
            let value = line[line.index(after: colon)...].trimmingCharacters(in: .whitespaces)
            headers[key] = value
        }
        return SSDPMessage(statusLine: status, headers: headers, sourceIPv4: sourceIPv4)
    }

    public static func ipv4(fromLocation location: String) -> String? {
        guard let url = URL(string: location), let host = url.host else { return nil }
        if IPv4Subnet.parseIPv4(host) != nil { return host }
        return nil
    }
}
