import Foundation

public enum DeviceExportFormat: String, Sendable, CaseIterable, Identifiable {
    case json
    case csv

    public var id: String { rawValue }

    public var fileExtension: String { rawValue }

    public var utiHint: String {
        switch self {
        case .json: return "public.json"
        case .csv: return "public.comma-separated-values-text"
        }
    }
}

public enum DeviceExporter: Sendable {
    public static func jsonData(devices: [NetworkDevice], pretty: Bool = true) throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = pretty ? [.prettyPrinted, .sortedKeys] : [.sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        return try encoder.encode(devices)
    }

    public static func csvString(devices: [NetworkDevice]) -> String {
        let header = [
            "id", "displayName", "ipv4", "ipv6", "macAddress", "vendor", "hostname",
            "category", "online", "openPorts", "bonjourServices", "ssdpName",
            "manufacturer", "model", "firstSeen", "lastSeen", "sources"
        ]
        var rows = [header.joined(separator: ",")]
        let formatter = ISO8601DateFormatter()
        for device in devices {
            let values: [String] = [
                device.id,
                device.displayName,
                device.ipv4 ?? "",
                device.ipv6Addresses.joined(separator: " "),
                device.macAddress ?? "",
                device.vendor ?? "",
                device.hostname ?? "",
                device.category.displayName,
                device.isOnline ? "online" : "offline",
                device.openPorts.map(String.init).joined(separator: " "),
                device.bonjourServices.map(\.type).joined(separator: " "),
                device.ssdp?.friendlyName ?? "",
                device.ssdp?.manufacturer ?? "",
                device.ssdp?.modelName ?? device.txtMetadata["model"] ?? device.txtMetadata["am"] ?? "",
                formatter.string(from: device.firstSeen),
                formatter.string(from: device.lastSeen),
                device.sources.map(\.rawValue).joined(separator: " ")
            ]
            rows.append(values.map(escapeCSV).joined(separator: ","))
        }
        return rows.joined(separator: "\n") + "\n"
    }

    public static func data(devices: [NetworkDevice], format: DeviceExportFormat) throws -> Data {
        switch format {
        case .json:
            return try jsonData(devices: devices)
        case .csv:
            return Data(csvString(devices: devices).utf8)
        }
    }

    private static func escapeCSV(_ value: String) -> String {
        if value.contains(",") || value.contains("\"") || value.contains("\n") {
            return "\"\(value.replacingOccurrences(of: "\"", with: "\"\""))\""
        }
        return value
    }
}
