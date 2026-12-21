import Foundation

public enum ControllerInventoryParserError: Error, Equatable, Sendable {
    case invalidJSON
    case devicesPathNotFound
}

/// Parses generic, UniFi, and Aruba-style controller JSON into inventory records.
public enum ControllerInventoryParser: Sendable {
    public static func parse(_ data: Data, mapping: ControllerFieldMapping = .generic) throws -> [ControllerInventoryRecord] {
        let json = try JSONSerialization.jsonObject(with: data)
        let array = try extractArray(json, path: mapping.devicesPath)
        return array.compactMap { item in
            guard let object = item as? [String: Any] else { return nil }
            return record(from: object, mapping: mapping)
        }
    }

    public static func parseDetectingFormat(_ data: Data) throws -> [ControllerInventoryRecord] {
        let json = try JSONSerialization.jsonObject(with: data)
        if json is [Any] {
            return try parse(data, mapping: ControllerFieldMapping(devicesPath: ""))
        }
        guard let object = json as? [String: Any] else {
            throw ControllerInventoryParserError.invalidJSON
        }
        if object["data"] is [Any] {
            return try parse(data, mapping: .unifiClients)
        }
        if object["clients"] is [Any] {
            return try parse(data, mapping: .arubaClients)
        }
        if object["devices"] is [Any] {
            return try parse(data, mapping: .generic)
        }
        throw ControllerInventoryParserError.devicesPathNotFound
    }

    private static func extractArray(_ json: Any, path: String) throws -> [Any] {
        if path.isEmpty {
            if let array = json as? [Any] { return array }
            throw ControllerInventoryParserError.devicesPathNotFound
        }
        var current: Any = json
        for part in path.split(separator: ".") {
            guard let object = current as? [String: Any], let next = object[String(part)] else {
                throw ControllerInventoryParserError.devicesPathNotFound
            }
            current = next
        }
        guard let array = current as? [Any] else {
            throw ControllerInventoryParserError.devicesPathNotFound
        }
        return array
    }

    private static func record(from object: [String: Any], mapping: ControllerFieldMapping) -> ControllerInventoryRecord? {
        let ip = stringValue(object[mapping.ipKey]) ?? stringValue(object["ipAddress"]) ?? stringValue(object["ipv4"])
        let macRaw = stringValue(object[mapping.macKey]) ?? stringValue(object["macAddress"]) ?? stringValue(object["macaddr"])
        let mac = macRaw.flatMap(MACAddress.normalize)
        let hostname = stringValue(object[mapping.hostnameKey]) ?? stringValue(object["host_name"])
        let name = stringValue(object[mapping.nameKey]) ?? stringValue(object["friendlyName"])
        let vendor = stringValue(object[mapping.vendorKey]) ?? stringValue(object["manufacturer"]) ?? stringValue(object["oui"])

        if ip == nil && mac == nil && hostname == nil && name == nil {
            return nil
        }

        var extra: [String: String] = [:]
        for (key, value) in object {
            if let string = stringValue(value) {
                extra[key] = string
            }
        }

        return ControllerInventoryRecord(
            ipv4: ip,
            macAddress: mac,
            hostname: hostname,
            name: name,
            vendor: vendor,
            extra: extra
        )
    }

    private static func stringValue(_ value: Any?) -> String? {
        switch value {
        case let string as String:
            let trimmed = string.trimmingCharacters(in: .whitespacesAndNewlines)
            return trimmed.isEmpty ? nil : trimmed
        case let number as NSNumber:
            return number.stringValue
        default:
            return nil
        }
    }
}
