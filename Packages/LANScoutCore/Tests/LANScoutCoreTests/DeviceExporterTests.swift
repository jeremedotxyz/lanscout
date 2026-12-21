import XCTest
@testable import LANScoutCore

final class DeviceExporterTests: XCTestCase {
    func testJSONAndCSVExport() throws {
        let device = NetworkDevice(
            id: "ip:192.168.1.10",
            ipv4: "192.168.1.10",
            macAddress: "00:1b:63:aa:bb:cc",
            vendor: "Apple",
            hostname: "phone.local",
            displayName: "Lab Phone",
            openPorts: [62078],
            category: .iPhoneOrIPad,
            sources: [.tcpProbe, .arp]
        )
        let json = try DeviceExporter.jsonData(devices: [device])
        let decoded = try JSONDecoder.iso8601.decode([NetworkDevice].self, from: json)
        XCTAssertEqual(decoded.first?.displayName, "Lab Phone")

        let csv = DeviceExporter.csvString(devices: [device])
        XCTAssertTrue(csv.contains("displayName"))
        XCTAssertTrue(csv.contains("Lab Phone"))
        XCTAssertTrue(csv.contains("192.168.1.10"))
        XCTAssertTrue(csv.contains("iPhone / iPad"))
    }
}

private extension JSONDecoder {
    static var iso8601: JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }
}
