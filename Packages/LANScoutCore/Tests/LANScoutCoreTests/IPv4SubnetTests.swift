import XCTest
@testable import LANScoutCore

final class IPv4SubnetTests: XCTestCase {
    func testPrefixFromNetmask() throws {
        XCTAssertEqual(IPv4Subnet.prefixLength(fromNetmask: "255.255.255.0"), 24)
        XCTAssertEqual(IPv4Subnet.prefixLength(fromNetmask: "255.255.0.0"), 16)
        XCTAssertEqual(IPv4Subnet.prefixLength(fromNetmask: "255.255.255.252"), 30)
        XCTAssertNil(IPv4Subnet.prefixLength(fromNetmask: "255.0.255.0"))
    }

    func testCIDRAndHostEnumerationForSlash24() throws {
        let subnet = try IPv4Subnet(address: "192.168.10.42", netmask: "255.255.255.0")
        XCTAssertEqual(subnet.prefixLength, 24)
        XCTAssertEqual(subnet.cidrNotation, "192.168.10.0/24")
        let hosts = subnet.enumerableHostAddresses()
        XCTAssertEqual(hosts.count, 254)
        XCTAssertEqual(hosts.first, "192.168.10.1")
        XCTAssertEqual(hosts.last, "192.168.10.254")
        XCTAssertFalse(hosts.contains("192.168.10.0"))
        XCTAssertFalse(hosts.contains("192.168.10.255"))
    }

    func testLargeSubnetIsLimitedToLocalSlash24() throws {
        let subnet = try IPv4Subnet(address: "10.20.30.40", prefixLength: 16)
        XCTAssertEqual(subnet.cidrNotation, "10.20.0.0/16")
        let hosts = subnet.enumerableHostAddresses()
        XCTAssertEqual(hosts.count, 254)
        XCTAssertEqual(hosts.first, "10.20.30.1")
        XCTAssertEqual(hosts.last, "10.20.30.254")
        XCTAssertFalse(hosts.contains("10.20.31.1"))
    }

    func testInvalidAddressThrows() {
        XCTAssertThrowsError(try IPv4Subnet(address: "192.168.1", netmask: "255.255.255.0"))
        XCTAssertThrowsError(try IPv4Subnet(address: "192.168.1.1", prefixLength: 33))
    }

    func testScopeSuffixIsStripped() {
        XCTAssertEqual(IPAddressSanitizer.stripScope("10.112.0.2%en0"), "10.112.0.2")
        XCTAssertEqual(IPAddressSanitizer.stripScope("fe80::1%en0"), "fe80::1")
        XCTAssertEqual(IPAddressSanitizer.stripScope("192.168.1.8"), "192.168.1.8")
    }

    func testPrimaryInterfaceHasReadableName() throws {
        let iface = try XCTUnwrap(LocalInterfaceDetector.detectPrimaryInterface())
        XCTAssertFalse(iface.name.isEmpty)
        XCTAssertFalse(iface.name.contains { !$0.isLetter && !$0.isNumber })
        XCTAssertNotNil(IPv4Subnet.parseIPv4(iface.ipv4Address))
        XCTAssertGreaterThan(iface.cidrPrefix, 0)
    }
}
