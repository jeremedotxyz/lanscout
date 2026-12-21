import XCTest
@testable import LANScoutCore

final class ARPTableParserTests: XCTestCase {
    func testParsesBSDArpOutput() {
        let output = """
        ? (192.168.1.1) at 0:11:22:33:44:55 on en0 ifscope [ethernet]
        macbook.local (192.168.1.20) at aa:bb:cc:dd:ee:ff on en0 ifscope [ethernet]
        ? (192.168.1.9) at (incomplete) on en0 ifscope [ethernet]
        ? (192.168.1.30) at 8:0:27:1:2:3 on en0 ifscope [ethernet]
        """
        let entries = ARPTableParser.parse(output)
        XCTAssertEqual(entries.count, 3)
        XCTAssertEqual(entries[0].ipv4, "192.168.1.1")
        XCTAssertEqual(entries[0].macAddress, "00:11:22:33:44:55")
        XCTAssertNil(entries[0].hostname)
        XCTAssertEqual(entries[0].interfaceName, "en0")

        XCTAssertEqual(entries[1].hostname, "macbook.local")
        XCTAssertEqual(entries[1].macAddress, "aa:bb:cc:dd:ee:ff")

        XCTAssertEqual(entries[2].macAddress, "08:00:27:01:02:03")
    }

    func testRejectsGarbageLines() {
        XCTAssertNil(ARPTableParser.parseLine("not an arp line"))
        XCTAssertTrue(ARPTableParser.parse("").isEmpty)
    }
}
