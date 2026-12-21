import Foundation

#if canImport(Darwin)
import Darwin
#endif

public enum ReverseDNSResolver: Sendable {
    public static func hostname(forIPv4 address: String, timeout: TimeInterval = 1.0) async -> String? {
        await withCheckedContinuation { continuation in
            let gate = ResumeOnce(continuation)
            DispatchQueue.global(qos: .utility).async {
                gate.resume(returning: lookup(address))
            }
            DispatchQueue.global(qos: .utility).asyncAfter(deadline: .now() + timeout) {
                gate.resume(returning: nil)
            }
        }
    }

    public static func lookup(_ address: String) -> String? {
        var hints = addrinfo(
            ai_flags: AI_NUMERICHOST,
            ai_family: AF_INET,
            ai_socktype: SOCK_STREAM,
            ai_protocol: 0,
            ai_addrlen: 0,
            ai_canonname: nil,
            ai_addr: nil,
            ai_next: nil
        )
        var info: UnsafeMutablePointer<addrinfo>?
        let status = getaddrinfo(address, nil, &hints, &info)
        guard status == 0, let info else { return nil }
        defer { freeaddrinfo(info) }

        var hostname = [CChar](repeating: 0, count: Int(NI_MAXHOST))
        let result = getnameinfo(
            info.pointee.ai_addr,
            info.pointee.ai_addrlen,
            &hostname,
            socklen_t(hostname.count),
            nil,
            0,
            NI_NAMEREQD
        )
        guard result == 0 else { return nil }
        let bytes = hostname.prefix { $0 != 0 }.map { UInt8(bitPattern: $0) }
        let name = String(decoding: bytes, as: UTF8.self)
        if name == address { return nil }
        return name
    }
}
