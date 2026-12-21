import XCTest
@testable import LANScoutCore

final class OUIDatabaseTests: XCTestCase {
    func testBundledTableHasBroadCoverage() {
        XCTAssertGreaterThanOrEqual(OUIDatabase.shared.count, 500)
    }

    func testKnownVendorLookups() {
        let db = OUIDatabase.shared
        XCTAssertEqual(db.vendor(forMAC: "00:1B:63:00:00:01"), "Apple")
        XCTAssertEqual(db.vendor(forMAC: "b8:27:eb:12:34:56"), "Raspberry Pi")
        XCTAssertEqual(db.vendor(forMAC: "24-6F-28-AA-BB-CC"), "Espressif")
        XCTAssertEqual(db.vendor(forPrefix: "F09FC2"), "Ubiquiti")
        XCTAssertEqual(db.vendor(forMAC: "14:02:EC:00:11:22"), "Aruba/HPE")
    }

    func testMACNormalization() {
        XCTAssertEqual(MACAddress.normalize("0:1:2:3:4:5"), "00:01:02:03:04:05")
        XCTAssertEqual(MACAddress.normalize("AABBCCDDEEFF"), "aa:bb:cc:dd:ee:ff")
        XCTAssertNil(MACAddress.normalize("(incomplete)"))
        XCTAssertEqual(MACAddress.ouiPrefix("00:1b:63:aa:bb:cc"), "001B63")
    }

    func testInjectedTable() {
        let db = OUIDatabase(prefixes: ["AABBCC": "TestVendor"])
        XCTAssertEqual(db.vendor(forMAC: "aa:bb:cc:00:00:01"), "TestVendor")
        XCTAssertNil(db.vendor(forMAC: "11:22:33:00:00:01"))
    }
}
