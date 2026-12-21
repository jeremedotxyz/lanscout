import Foundation

public struct ARPEntry: Codable, Sendable, Hashable {
    public var hostname: String?
    public var ipv4: String
    public var macAddress: String
    public var interfaceName: String?

    public init(hostname: String? = nil, ipv4: String, macAddress: String, interfaceName: String? = nil) {
        self.hostname = hostname
        self.ipv4 = ipv4
        self.macAddress = macAddress
        self.interfaceName = interfaceName
    }
}

/// Parses BSD `arp -an` / `arp -a` output. Incomplete entries are skipped.
public enum ARPTableParser: Sendable {
    public static func parse(_ output: String) -> [ARPEntry] {
        var entries: [ARPEntry] = []
        for rawLine in output.split(whereSeparator: \.isNewline) {
            let line = String(rawLine).trimmingCharacters(in: .whitespaces)
            guard !line.isEmpty else { continue }
            if let entry = parseLine(line) {
                entries.append(entry)
            }
        }
        return entries
    }

    public static func parseLine(_ line: String) -> ARPEntry? {
        // Examples:
        // ? (192.168.1.1) at 0:11:22:33:44:55 on en0 ifscope [ethernet]
        // router.local (192.168.1.1) at aa:bb:cc:dd:ee:ff on en0 ifscope [ethernet]
        // ? (192.168.1.9) at (incomplete) on en0 ifscope [ethernet]
        guard let open = line.firstIndex(of: "("),
              let close = line[open...].firstIndex(of: ")") else {
            return nil
        }
        let ip = String(line[line.index(after: open)..<close])
        guard IPv4Subnet.parseIPv4(ip) != nil else { return nil }

        let hostPart = String(line[..<open]).trimmingCharacters(in: .whitespaces)
        let hostname: String? = (hostPart.isEmpty || hostPart == "?") ? nil : hostPart

        guard let atRange = line.range(of: " at ") else { return nil }
        let afterAt = line[atRange.upperBound...]
        let macToken = afterAt.split(separator: " ").first.map(String.init) ?? ""
        guard let mac = MACAddress.normalize(macToken) else { return nil }

        var interfaceName: String?
        if let onRange = line.range(of: " on ") {
            let afterOn = line[onRange.upperBound...]
            interfaceName = afterOn.split(separator: " ").first.map(String.init)
        }

        return ARPEntry(hostname: hostname, ipv4: ip, macAddress: mac, interfaceName: interfaceName)
    }
}
