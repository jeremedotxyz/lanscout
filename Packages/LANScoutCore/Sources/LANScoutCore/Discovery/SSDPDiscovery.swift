import Foundation

#if canImport(Darwin)
import Darwin
#endif

/// Standard SSDP M-SEARCH against 239.255.255.250:1900 plus UPnP description fetch.
public struct SSDPDiscovery: Sendable {
    public init() {}

    public func search(duration: TimeInterval = 3.5) async -> [(ipv4: String, description: SSDPDescription)] {
        let messages = await sendMSearch(duration: duration)
        var byIP: [String: SSDPDescription] = [:]

        await withTaskGroup(of: (String, SSDPDescription)?.self) { group in
            for message in messages {
                group.addTask {
                    await self.enrich(message)
                }
            }
            for await item in group {
                guard let item else { continue }
                if var existing = byIP[item.0] {
                    existing = merge(existing, item.1)
                    byIP[item.0] = existing
                } else {
                    byIP[item.0] = item.1
                }
            }
        }

        return byIP.map { ($0.key, $0.value) }.sorted { $0.ipv4 < $1.ipv4 }
    }

    private func enrich(_ message: SSDPMessage) async -> (String, SSDPDescription)? {
        var description = SSDPDescription(
            location: message.location,
            server: message.server,
            searchTarget: message.searchTarget,
            usn: message.usn
        )
        var ip = message.sourceIPv4
        if let location = message.location {
            if ip == nil {
                ip = SSDPMessageParser.ipv4(fromLocation: location)
            }
            if let xml = await fetchDescription(location) {
                let parsed = UPnPDescriptionParser.parse(xml)
                description.friendlyName = parsed.friendlyName
                description.manufacturer = parsed.manufacturer
                description.modelName = parsed.modelName
                description.modelNumber = parsed.modelNumber
                description.deviceType = parsed.deviceType
                description.udn = parsed.udn
                description.presentationURL = parsed.presentationURL
            }
        }
        guard let ip else { return nil }
        return (ip, description)
    }

    private func fetchDescription(_ location: String) async -> String? {
        guard let url = URL(string: location) else { return nil }
        var request = URLRequest(url: url, timeoutInterval: 2.0)
        request.httpMethod = "GET"
        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            if let http = response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
                return nil
            }
            return String(data: data, encoding: .utf8) ?? String(data: data, encoding: .isoLatin1)
        } catch {
            return nil
        }
    }

    private func merge(_ lhs: SSDPDescription, _ rhs: SSDPDescription) -> SSDPDescription {
        SSDPDescription(
            location: lhs.location ?? rhs.location,
            server: lhs.server ?? rhs.server,
            searchTarget: lhs.searchTarget ?? rhs.searchTarget,
            usn: lhs.usn ?? rhs.usn,
            friendlyName: lhs.friendlyName ?? rhs.friendlyName,
            manufacturer: lhs.manufacturer ?? rhs.manufacturer,
            modelName: lhs.modelName ?? rhs.modelName,
            modelNumber: lhs.modelNumber ?? rhs.modelNumber,
            deviceType: lhs.deviceType ?? rhs.deviceType,
            udn: lhs.udn ?? rhs.udn,
            presentationURL: lhs.presentationURL ?? rhs.presentationURL
        )
    }

    private func sendMSearch(duration: TimeInterval) async -> [SSDPMessage] {
        await withCheckedContinuation { continuation in
            DispatchQueue.global(qos: .utility).async {
                continuation.resume(returning: Self.performMSearch(duration: duration))
            }
        }
    }

    private static func performMSearch(duration: TimeInterval) -> [SSDPMessage] {
        let fd = socket(AF_INET, SOCK_DGRAM, IPPROTO_UDP)
        guard fd >= 0 else { return [] }
        defer { close(fd) }

        var reuse: Int32 = 1
        setsockopt(fd, SOL_SOCKET, SO_REUSEADDR, &reuse, socklen_t(MemoryLayout<Int32>.size))
        #if os(macOS)
        setsockopt(fd, SOL_SOCKET, SO_REUSEPORT, &reuse, socklen_t(MemoryLayout<Int32>.size))
        #endif

        var timeout = timeval(tv_sec: 0, tv_usec: 250_000)
        setsockopt(fd, SOL_SOCKET, SO_RCVTIMEO, &timeout, socklen_t(MemoryLayout<timeval>.size))

        var bindAddr = sockaddr_in()
        bindAddr.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
        bindAddr.sin_family = sa_family_t(AF_INET)
        bindAddr.sin_port = 0
        bindAddr.sin_addr = in_addr(s_addr: INADDR_ANY)
        let bindResult = withUnsafePointer(to: &bindAddr) { pointer in
            pointer.withMemoryRebound(to: sockaddr.self, capacity: 1) { sockPtr in
                bind(fd, sockPtr, socklen_t(MemoryLayout<sockaddr_in>.size))
            }
        }
        guard bindResult == 0 else { return [] }

        let payload = [
            "M-SEARCH * HTTP/1.1",
            "HOST: 239.255.255.250:1900",
            "MAN: \"ssdp:discover\"",
            "MX: 2",
            "ST: ssdp:all",
            "",
            ""
        ].joined(separator: "\r\n")
        guard let data = payload.data(using: .utf8) else { return [] }

        var dest = sockaddr_in()
        dest.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
        dest.sin_family = sa_family_t(AF_INET)
        dest.sin_port = UInt16(1900).bigEndian
        dest.sin_addr = in_addr(s_addr: inet_addr("239.255.255.250"))

        data.withUnsafeBytes { buffer in
            _ = withUnsafePointer(to: &dest) { pointer in
                pointer.withMemoryRebound(to: sockaddr.self, capacity: 1) { sockPtr in
                    sendto(fd, buffer.baseAddress, data.count, 0, sockPtr, socklen_t(MemoryLayout<sockaddr_in>.size))
                }
            }
        }

        var messages: [SSDPMessage] = []
        let deadline = Date().addingTimeInterval(duration)
        var buffer = [UInt8](repeating: 0, count: 4096)

        while Date() < deadline {
            var source = sockaddr_in()
            var sourceLen = socklen_t(MemoryLayout<sockaddr_in>.size)
            let received = withUnsafeMutablePointer(to: &source) { pointer in
                pointer.withMemoryRebound(to: sockaddr.self, capacity: 1) { sockPtr in
                    recvfrom(fd, &buffer, buffer.count, 0, sockPtr, &sourceLen)
                }
            }
            if received > 0 {
                let raw = String(decoding: buffer.prefix(received), as: UTF8.self)
                var ipBuffer = [CChar](repeating: 0, count: Int(INET_ADDRSTRLEN))
                var addr = source.sin_addr
                inet_ntop(AF_INET, &addr, &ipBuffer, socklen_t(INET_ADDRSTRLEN))
                let sourceIP = String(decoding: ipBuffer.prefix { $0 != 0 }.map { UInt8(bitPattern: $0) }, as: UTF8.self)
                if let parsed = SSDPMessageParser.parse(raw, sourceIPv4: sourceIP) {
                    messages.append(parsed)
                }
            }
        }
        return messages
    }
}
