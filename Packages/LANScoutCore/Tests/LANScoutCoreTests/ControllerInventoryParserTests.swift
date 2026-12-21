import XCTest
@testable import LANScoutCore

final class ControllerInventoryParserTests: XCTestCase {
    func testGenericDevicesArray() throws {
        let json = """
        {
          "devices": [
            {"ip": "10.0.1.20", "mac": "00:1B:63:AA:BB:CC", "hostname": "iphone-lab", "name": "Lab iPhone", "vendor": "Apple"},
            {"ip": "10.0.1.21", "mac": "B8:27:EB:00:11:22", "hostname": "pi-kiosk"}
          ]
        }
        """.data(using: .utf8)!

        let records = try ControllerInventoryParser.parse(json, mapping: .generic)
        XCTAssertEqual(records.count, 2)
        XCTAssertEqual(records[0].ipv4, "10.0.1.20")
        XCTAssertEqual(records[0].macAddress, "00:1b:63:aa:bb:cc")
        XCTAssertEqual(records[0].name, "Lab iPhone")
        XCTAssertEqual(records[1].hostname, "pi-kiosk")
    }

    func testUniFiClientList() throws {
        let json = """
        {
          "meta": {"rc": "ok"},
          "data": [
            {"ip": "10.4.0.15", "mac": "f0:9f:c2:11:22:33", "hostname": "ap-office", "name": "Office AP", "oui": "Ubiquiti"}
          ]
        }
        """.data(using: .utf8)!

        let records = try ControllerInventoryParser.parseDetectingFormat(json)
        XCTAssertEqual(records.count, 1)
        XCTAssertEqual(records[0].macAddress, "f0:9f:c2:11:22:33")
        XCTAssertEqual(records[0].vendor, "Ubiquiti")
        XCTAssertEqual(records[0].name, "Office AP")
    }

    func testArubaClientList() throws {
        let json = """
        {
          "clients": [
            {"ip_address": "10.8.0.9", "macaddr": "1402ecabcdef", "hostname": "printer-3", "name": "Hall Printer", "manufacturer": "HP"}
          ]
        }
        """.data(using: .utf8)!

        let records = try ControllerInventoryParser.parse(json, mapping: .arubaClients)
        XCTAssertEqual(records.count, 1)
        XCTAssertEqual(records[0].ipv4, "10.8.0.9")
        XCTAssertEqual(records[0].macAddress, "14:02:ec:ab:cd:ef")
        XCTAssertEqual(records[0].vendor, "HP")
    }

    func testRootArray() throws {
        let json = """
        [{"ip": "192.168.0.5", "mac": "00:11:22:33:44:55", "hostname": "nas"}]
        """.data(using: .utf8)!
        let records = try ControllerInventoryParser.parseDetectingFormat(json)
        XCTAssertEqual(records.first?.hostname, "nas")
    }
}
