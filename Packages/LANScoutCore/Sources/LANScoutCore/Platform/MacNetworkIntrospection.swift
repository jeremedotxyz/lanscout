#if os(macOS)
import Foundation

/// macOS-only helpers that use standard system tools (`ping`, `arp`) available to a normal user process.
public enum MacNetworkIntrospection: Sendable {
    public static func pingSweep(hosts: [String], timeoutMilliseconds: Int = 300, concurrency: Int = 32) async -> Set<String> {
        await withTaskGroup(of: String?.self) { group in
            var iterator = hosts.makeIterator()
            var inFlight = 0
            var alive: Set<String> = []

            func enqueue() {
                while inFlight < concurrency, let host = iterator.next() {
                    inFlight += 1
                    group.addTask {
                        await ping(host, timeoutMilliseconds: timeoutMilliseconds) ? host : nil
                    }
                }
            }

            enqueue()
            for await result in group {
                inFlight -= 1
                if let result { alive.insert(result) }
                enqueue()
            }
            return alive
        }
    }

    public static func ping(_ host: String, timeoutMilliseconds: Int = 300) async -> Bool {
        await withCheckedContinuation { continuation in
            DispatchQueue.global(qos: .utility).async {
                let process = Process()
                process.executableURL = URL(fileURLWithPath: "/sbin/ping")
                process.arguments = ["-c", "1", "-W", "\(timeoutMilliseconds)", "-t", "1", host]
                process.standardOutput = FileHandle.nullDevice
                process.standardError = FileHandle.nullDevice
                do {
                    try process.run()
                    process.waitUntilExit()
                    continuation.resume(returning: process.terminationStatus == 0)
                } catch {
                    continuation.resume(returning: false)
                }
            }
        }
    }

    public static func readARPTable() -> [ARPEntry] {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/sbin/arp")
        process.arguments = ["-an"]
        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = FileHandle.nullDevice
        do {
            try process.run()
            process.waitUntilExit()
            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            let output = String(data: data, encoding: .utf8) ?? ""
            return ARPTableParser.parse(output)
        } catch {
            return []
        }
    }
}
#endif
