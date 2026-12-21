import Foundation

public enum ControllerClientError: Error, LocalizedError, Sendable {
    case invalidURL
    case httpStatus(Int)
    case emptyBody

    public var errorDescription: String? {
        switch self {
        case .invalidURL: return "The controller URL is invalid."
        case .httpStatus(let code): return "The controller returned HTTP \(code)."
        case .emptyBody: return "The controller returned an empty body."
        }
    }
}

/// Minimal authorized REST client. Callers supply credentials they already administer.
public struct GenericRESTControllerClient: AuthorizedNetworkSource {
    public var displayName: String
    public var configuration: AuthorizedControllerConfiguration
    private let session: URLSession

    public init(configuration: AuthorizedControllerConfiguration, session: URLSession = .shared) {
        self.configuration = configuration
        self.displayName = configuration.displayName
        self.session = session
    }

    public func fetchInventory() async throws -> [ControllerInventoryRecord] {
        guard var components = URLComponents(string: configuration.baseURL) else {
            throw ControllerClientError.invalidURL
        }
        let basePath = components.path.hasSuffix("/") ? String(components.path.dropLast()) : components.path
        let extra = configuration.path.hasPrefix("/") ? configuration.path : "/\(configuration.path)"
        components.path = basePath + extra
        guard let url = components.url else { throw ControllerClientError.invalidURL }

        var request = URLRequest(url: url, timeoutInterval: 15)
        request.httpMethod = "GET"
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        if !configuration.authHeaderName.isEmpty, !configuration.authHeaderValue.isEmpty {
            request.setValue(configuration.authHeaderValue, forHTTPHeaderField: configuration.authHeaderName)
        }

        let (data, response) = try await session.data(for: request)
        if let http = response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
            throw ControllerClientError.httpStatus(http.statusCode)
        }
        guard !data.isEmpty else { throw ControllerClientError.emptyBody }

        do {
            return try ControllerInventoryParser.parse(data, mapping: configuration.mapping)
        } catch {
            return try ControllerInventoryParser.parseDetectingFormat(data)
        }
    }
}
