import Foundation

enum IPAddressSanitizer {
    /// Network.framework often appends an interface scope, e.g. `10.0.0.2%en0`.
    static func stripScope(_ address: String) -> String {
        if let index = address.firstIndex(of: "%") {
            return String(address[..<index])
        }
        return address
    }
}
