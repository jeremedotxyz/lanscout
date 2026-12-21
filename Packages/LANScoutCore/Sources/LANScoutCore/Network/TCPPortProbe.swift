import Foundation
import Network

public enum CommonServicePorts: Sendable {
    /// Benign, commonly advertised LAN service ports used only for reachability and classification.
    public static let probeList: [UInt16] = [22, 80, 443, 445, 548, 631, 5000, 7000, 8008, 8080, 62078]

    public static func label(for port: UInt16) -> String {
        switch port {
        case 22: return "SSH"
        case 80: return "HTTP"
        case 443: return "HTTPS"
        case 445: return "SMB"
        case 548: return "AFP"
        case 631: return "IPP"
        case 5000: return "UPnP / NAS"
        case 7000: return "AirPlay"
        case 8008: return "Cast"
        case 8080: return "HTTP alt"
        case 62078: return "lockdownd"
        default: return "TCP \(port)"
        }
    }
}

public enum TCPPortProbe: Sendable {
    /// Attempts a TCP handshake and cancels immediately. No payload is sent.
    public static func isOpen(host: String, port: UInt16, timeout: TimeInterval) async -> Bool {
        await withCheckedContinuation { continuation in
            let gate = ResumeOnce(continuation)
            let endpoint = NWEndpoint.hostPort(
                host: NWEndpoint.Host(host),
                port: NWEndpoint.Port(rawValue: port) ?? .any
            )
            let connection = NWConnection(to: endpoint, using: .tcp)
            let queue = DispatchQueue(label: "lanscout.tcp.\(host).\(port)")

            connection.stateUpdateHandler = { state in
                switch state {
                case .ready:
                    connection.cancel()
                    gate.resume(returning: true)
                case .failed, .cancelled:
                    gate.resume(returning: false)
                default:
                    break
                }
            }
            connection.start(queue: queue)
            queue.asyncAfter(deadline: .now() + timeout) {
                connection.cancel()
                gate.resume(returning: false)
            }
        }
    }

    public static func openPorts(
        host: String,
        ports: [UInt16] = CommonServicePorts.probeList,
        timeout: TimeInterval = 0.35
    ) async -> [UInt16] {
        await withTaskGroup(of: (UInt16, Bool).self) { group in
            for port in ports {
                group.addTask {
                    let open = await isOpen(host: host, port: port, timeout: timeout)
                    return (port, open)
                }
            }
            var found: [UInt16] = []
            for await (port, open) in group where open {
                found.append(port)
            }
            return found.sorted()
        }
    }
}
