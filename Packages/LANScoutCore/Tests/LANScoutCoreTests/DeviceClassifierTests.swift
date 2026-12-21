import XCTest
@testable import LANScoutCore

final class DeviceClassifierTests: XCTestCase {
    func testLockdowndPortClassifiesAsPhone() {
        let category = DeviceClassifier.classify(
            DeviceClassificationInput(openPorts: [62078])
        )
        XCTAssertEqual(category, .iPhoneOrIPad)
    }

    func testAFPPortClassifiesAsMac() {
        let category = DeviceClassifier.classify(
            DeviceClassificationInput(vendor: "Apple", openPorts: [548, 445])
        )
        XCTAssertEqual(category, .mac)
    }

    func testIPPServiceClassifiesAsPrinter() {
        let service = DiscoveredService(name: "OfficeJet", type: "_ipp._tcp")
        let category = DeviceClassifier.classify(
            DeviceClassificationInput(services: [service])
        )
        XCTAssertEqual(category, .printer)
    }

    func testGoogleCastClassifiesAsStreaming() {
        let service = DiscoveredService(name: "Living Room", type: "_googlecast._tcp", txt: ["md": "Chromecast"])
        let category = DeviceClassifier.classify(
            DeviceClassificationInput(services: [service])
        )
        XCTAssertEqual(category, .smartTVOrStreaming)
    }

    func testHomeKitClassifiesAsSmartHome() {
        let service = DiscoveredService(name: "Hue Bridge", type: "_hap._tcp")
        let category = DeviceClassifier.classify(
            DeviceClassificationInput(vendor: "Signify", services: [service])
        )
        XCTAssertEqual(category, .smartHomeOrSpeaker)
    }

    func testAppleTVModelTXT() {
        let category = DeviceClassifier.classify(
            DeviceClassificationInput(
                services: [DiscoveredService(name: "Lounge", type: "_airplay._tcp", txt: ["model": "AppleTV11,1"])],
                txt: ["model": "AppleTV11,1"]
            )
        )
        XCTAssertEqual(category, .appleTVOrHomePod)
    }

    func testGatewayGuessClassifiesAsRouter() {
        let category = DeviceClassifier.classify(
            DeviceClassificationInput(ipv4: "192.168.1.1", gatewayIPv4: "192.168.1.1")
        )
        XCTAssertEqual(category, .routerOrAP)
    }

    func testSSDPInternetGateway() {
        let ssdp = SSDPDescription(friendlyName: "Campus GW", deviceType: "urn:schemas-upnp-org:device:InternetGatewayDevice:1")
        let category = DeviceClassifier.classify(
            DeviceClassificationInput(ssdp: ssdp)
        )
        XCTAssertEqual(category, .routerOrAP)
    }

    func testSMBHostClassifiesAsComputer() {
        let category = DeviceClassifier.classify(
            DeviceClassificationInput(vendor: "Dell", openPorts: [445], services: [DiscoveredService(name: "WIN-PC", type: "_smb._tcp")])
        )
        XCTAssertEqual(category, .windowsOrLinuxPC)
    }

    func testUnknownWhenNoSignals() {
        XCTAssertEqual(DeviceClassifier.classify(DeviceClassificationInput()), .unknown)
    }

    func testCategorySymbolsArePresent() {
        for category in DeviceCategory.allCases {
            XCTAssertFalse(category.symbolName.isEmpty)
            XCTAssertFalse(category.displayName.isEmpty)
        }
    }
}
