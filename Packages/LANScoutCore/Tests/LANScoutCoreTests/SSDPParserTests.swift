import XCTest
@testable import LANScoutCore

final class SSDPParserTests: XCTestCase {
    func testParsesMSearchResponseHeaders() {
        let raw = """
        HTTP/1.1 200 OK\r
        CACHE-CONTROL: max-age=1800\r
        LOCATION: http://192.168.1.1:49152/rootDesc.xml\r
        SERVER: Linux/3.14 UPnP/1.0 MiniUPnPd/1.9\r
        ST: upnp:rootdevice\r
        USN: uuid:1234::upnp:rootdevice\r
        \r

        """
        let message = SSDPMessageParser.parse(raw, sourceIPv4: "192.168.1.1")
        XCTAssertEqual(message?.location, "http://192.168.1.1:49152/rootDesc.xml")
        XCTAssertEqual(message?.server, "Linux/3.14 UPnP/1.0 MiniUPnPd/1.9")
        XCTAssertEqual(message?.searchTarget, "upnp:rootdevice")
        XCTAssertEqual(message?.usn, "uuid:1234::upnp:rootdevice")
        XCTAssertEqual(SSDPMessageParser.ipv4(fromLocation: message!.location!), "192.168.1.1")
    }

    func testParsesUPnPDescriptionXML() {
        let xml = """
        <?xml version="1.0"?>
        <root xmlns="urn:schemas-upnp-org:device-1-0">
          <device>
            <deviceType>urn:schemas-upnp-org:device:InternetGatewayDevice:1</deviceType>
            <friendlyName>Lab Gateway</friendlyName>
            <manufacturer>Ubiquiti</manufacturer>
            <modelName>UDM-Pro</modelName>
            <modelNumber>UDM-Pro</modelNumber>
            <UDN>uuid:abcd</UDN>
            <presentationURL>http://192.168.1.1</presentationURL>
          </device>
        </root>
        """
        let parsed = UPnPDescriptionParser.parse(xml)
        XCTAssertEqual(parsed.friendlyName, "Lab Gateway")
        XCTAssertEqual(parsed.manufacturer, "Ubiquiti")
        XCTAssertEqual(parsed.modelName, "UDM-Pro")
        XCTAssertEqual(parsed.modelNumber, "UDM-Pro")
        XCTAssertEqual(parsed.deviceType, "urn:schemas-upnp-org:device:InternetGatewayDevice:1")
        XCTAssertEqual(parsed.udn, "uuid:abcd")
        XCTAssertEqual(parsed.presentationURL, "http://192.168.1.1")
    }

    func testNamespacedElementsStillParse() {
        let xml = """
        <root>
          <device>
            <friendlyName>Speaker</friendlyName>
            <manufacturer>Sonos</manufacturer>
            <modelName>One</modelName>
          </device>
        </root>
        """
        let parsed = UPnPDescriptionParser.parse(xml)
        XCTAssertEqual(parsed.friendlyName, "Speaker")
        XCTAssertEqual(parsed.manufacturer, "Sonos")
        XCTAssertEqual(parsed.modelName, "One")
    }
}
