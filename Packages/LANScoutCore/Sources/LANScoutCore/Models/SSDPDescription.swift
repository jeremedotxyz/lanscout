import Foundation

/// Parsed SSDP advertisement plus optional UPnP device description XML.
public struct SSDPDescription: Codable, Sendable, Hashable {
    public var location: String?
    public var server: String?
    public var searchTarget: String?
    public var usn: String?
    public var friendlyName: String?
    public var manufacturer: String?
    public var modelName: String?
    public var modelNumber: String?
    public var deviceType: String?
    public var udn: String?
    public var presentationURL: String?

    public init(
        location: String? = nil,
        server: String? = nil,
        searchTarget: String? = nil,
        usn: String? = nil,
        friendlyName: String? = nil,
        manufacturer: String? = nil,
        modelName: String? = nil,
        modelNumber: String? = nil,
        deviceType: String? = nil,
        udn: String? = nil,
        presentationURL: String? = nil
    ) {
        self.location = location
        self.server = server
        self.searchTarget = searchTarget
        self.usn = usn
        self.friendlyName = friendlyName
        self.manufacturer = manufacturer
        self.modelName = modelName
        self.modelNumber = modelNumber
        self.deviceType = deviceType
        self.udn = udn
        self.presentationURL = presentationURL
    }
}
