import Foundation

/// Extracts common UPnP device description fields from XML.
public enum UPnPDescriptionParser: Sendable {
    public static func parse(_ xml: String) -> SSDPDescription {
        let collector = UPnPXMLCollector()
        let parser = XMLParser(data: Data(xml.utf8))
        parser.delegate = collector
        parser.parse()
        return SSDPDescription(
            friendlyName: collector.friendlyName,
            manufacturer: collector.manufacturer,
            modelName: collector.modelName,
            modelNumber: collector.modelNumber,
            deviceType: collector.deviceType,
            udn: collector.udn,
            presentationURL: collector.presentationURL
        )
    }
}

private final class UPnPXMLCollector: NSObject, XMLParserDelegate {
    var friendlyName: String?
    var manufacturer: String?
    var modelName: String?
    var modelNumber: String?
    var deviceType: String?
    var udn: String?
    var presentationURL: String?

    private var currentElement: String?
    private var buffer = ""

    func parser(
        _ parser: XMLParser,
        didStartElement elementName: String,
        namespaceURI: String?,
        qualifiedName qName: String?,
        attributes attributeDict: [String: String] = [:]
    ) {
        currentElement = localName(elementName)
        buffer = ""
    }

    func parser(_ parser: XMLParser, foundCharacters string: String) {
        buffer += string
    }

    func parser(
        _ parser: XMLParser,
        didEndElement elementName: String,
        namespaceURI: String?,
        qualifiedName qName: String?
    ) {
        let name = localName(elementName)
        let value = buffer.trimmingCharacters(in: .whitespacesAndNewlines)
        if !value.isEmpty {
            switch name {
            case "friendlyName" where friendlyName == nil:
                friendlyName = value
            case "manufacturer" where manufacturer == nil:
                manufacturer = value
            case "modelName" where modelName == nil:
                modelName = value
            case "modelNumber" where modelNumber == nil:
                modelNumber = value
            case "deviceType" where deviceType == nil:
                deviceType = value
            case "UDN" where udn == nil:
                udn = value
            case "presentationURL" where presentationURL == nil:
                presentationURL = value
            default:
                break
            }
        }
        currentElement = nil
        buffer = ""
    }

    private func localName(_ elementName: String) -> String {
        if let idx = elementName.firstIndex(of: ":") {
            return String(elementName[elementName.index(after: idx)...])
        }
        return elementName
    }
}
