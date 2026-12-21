import Foundation
import Network

public enum BonjourServiceCatalog: Sendable {
    public static let types: [String] = [
        "_airplay._tcp",
        "_raop._tcp",
        "_companion-link._tcp",
        "_apple-mobdev2._tcp",
        "_homekit._tcp",
        "_hap._tcp",
        "_googlecast._tcp",
        "_spotify-connect._tcp",
        "_ipp._tcp",
        "_printer._tcp",
        "_smb._tcp",
        "_ssh._tcp",
        "_http._tcp",
        "_https._tcp",
        "_workstation._tcp",
        "_rdlink._tcp"
    ]
}

/// Multi-type `NWBrowser` scan. Uses only the system Bonjour APIs.
public final class BonjourBrowser: @unchecked Sendable {
    public init() {}

    public func browse(
        types: [String] = BonjourServiceCatalog.types,
        duration: TimeInterval = 6.0
    ) async -> [DiscoveredService] {
        await withTaskGroup(of: [DiscoveredService].self) { group in
            for type in types {
                group.addTask {
                    await self.browse(type: type, duration: duration)
                }
            }
            var merged: [DiscoveredService] = []
            for await services in group {
                merged.append(contentsOf: services)
            }
            return merged
        }
    }

    private func browse(type: String, duration: TimeInterval) async -> [DiscoveredService] {
        let collector = BonjourResultCollector()
        let descriptor = NWBrowser.Descriptor.bonjourWithTXTRecord(type: type, domain: "local.")
        let parameters = NWParameters()
        parameters.includePeerToPeer = false
        let browser = NWBrowser(for: descriptor, using: parameters)
        let queue = DispatchQueue(label: "lanscout.bonjour.\(type)")

        browser.browseResultsChangedHandler = { results, _ in
            collector.replace(with: results, type: type)
        }
        browser.stateUpdateHandler = { _ in }
        browser.start(queue: queue)

        try? await Task.sleep(nanoseconds: UInt64(duration * 1_000_000_000))
        browser.cancel()

        let snapshot = collector.snapshot()
        return await resolve(snapshot)
    }

    private func resolve(_ services: [DiscoveredService]) async -> [DiscoveredService] {
        await withTaskGroup(of: DiscoveredService.self) { group in
            for service in services {
                group.addTask {
                    await BonjourEndpointResolver.resolve(service)
                }
            }
            var resolved: [DiscoveredService] = []
            for await service in group {
                resolved.append(service)
            }
            return resolved
        }
    }
}

private final class BonjourResultCollector: @unchecked Sendable {
    private let lock = NSLock()
    private var services: [String: DiscoveredService] = [:]

    func replace(with results: Set<NWBrowser.Result>, type: String) {
        var next: [String: DiscoveredService] = [:]
        for result in results {
            guard case let .service(name, resultType, domain, _) = result.endpoint else { continue }
            var txt: [String: String] = [:]
            if case let .bonjour(record) = result.metadata {
                txt = Self.dictionary(from: record)
            }
            let service = DiscoveredService(
                name: name,
                type: resultType.isEmpty ? type : resultType,
                domain: domain,
                txt: txt
            )
            next[service.id] = service
        }
        lock.lock()
        services = next
        lock.unlock()
    }

    func snapshot() -> [DiscoveredService] {
        lock.lock()
        defer { lock.unlock() }
        return Array(services.values)
    }

    static func dictionary(from record: NWTXTRecord) -> [String: String] {
        var txt = record.dictionary
        if txt.isEmpty {
            for (key, value) in record {
                switch value {
                case .string(let string):
                    txt[key] = string
                case .data(let data):
                    txt[key] = String(data: data, encoding: .utf8) ?? data.base64EncodedString()
                case .empty:
                    txt[key] = ""
                case .none:
                    break
                @unknown default:
                    break
                }
            }
        }
        return txt
    }
}

enum BonjourEndpointResolver {
    static func resolve(_ service: DiscoveredService, timeout: TimeInterval = 1.5) async -> DiscoveredService {
        await withCheckedContinuation { continuation in
            let gate = ResumeOnce(continuation)
            let endpoint = NWEndpoint.service(
                name: service.name,
                type: service.type,
                domain: service.domain,
                interface: nil
            )
            let connection = NWConnection(to: endpoint, using: .tcp)
            let queue = DispatchQueue(label: "lanscout.resolve.\(service.id)")
            let box = ResolvedServiceBox(service)

            connection.stateUpdateHandler = { state in
                switch state {
                case .ready:
                    var updated = box.service
                    if let remote = connection.currentPath?.remoteEndpoint {
                        apply(remote, to: &updated)
                    }
                    connection.cancel()
                    gate.resume(returning: updated)
                case .failed, .cancelled:
                    gate.resume(returning: box.service)
                default:
                    break
                }
            }
            connection.start(queue: queue)
            queue.asyncAfter(deadline: .now() + timeout) {
                connection.cancel()
                gate.resume(returning: box.service)
            }
        }
    }

    private static func apply(_ endpoint: NWEndpoint, to service: inout DiscoveredService) {
        switch endpoint {
        case .hostPort(let host, let port):
            service.port = port.rawValue
            switch host {
            case .ipv4(let address):
                service.ipv4Addresses = [IPAddressSanitizer.stripScope("\(address)")]
            case .ipv6(let address):
                service.ipv6Addresses = [IPAddressSanitizer.stripScope("\(address)")]
            case .name(let name, _):
                service.hostname = name
            @unknown default:
                break
            }
        default:
            break
        }
    }
}

private final class ResolvedServiceBox: @unchecked Sendable {
    let service: DiscoveredService
    init(_ service: DiscoveredService) { self.service = service }
}
