import Foundation
import LANScoutCore
import SwiftUI

@MainActor
final class MobileScanViewModel: ObservableObject {
    @Published var devices: [NetworkDevice] = []
    @Published var interfaceInfo: LocalNetworkInterface?
    @Published var progress = ScanProgress()
    @Published var warnings: [String] = []
    @Published var searchText = ""
    @Published var selectedCategory: DeviceCategory?
    @Published var isScanning = false
    @Published var autoRefreshEnabled = false
    @Published var autoRefreshSeconds: Double = 45
    @Published var lastScanDate: Date?
    @Published var errorMessage: String?
    @Published var controller = AuthorizedControllerConfiguration()
    @Published var showSettings = false

    private let engine = DiscoveryEngine()
    private var scanTask: Task<Void, Never>?
    private var autoRefreshTask: Task<Void, Never>?
    private let defaultsKey = "lanscout.controller.config"

    init() {
        loadController()
        interfaceInfo = LocalInterfaceDetector.detectPrimaryInterface()
    }

    var filteredDevices: [NetworkDevice] {
        devices.filter { device in
            if let selectedCategory, device.category != selectedCategory { return false }
            let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !query.isEmpty else { return true }
            let haystack = [
                device.displayName,
                device.ipv4 ?? "",
                device.hostname ?? "",
                device.vendor ?? "",
                device.macAddress ?? "",
                device.category.displayName
            ].joined(separator: " ").lowercased()
            return haystack.contains(query.lowercased())
        }
    }

    var onlineCount: Int { devices.filter(\.isOnline).count }

    func startScan() {
        scanTask?.cancel()
        scanTask = Task { await runScan() }
    }

    func toggleAutoRefresh() {
        autoRefreshEnabled.toggle()
        restartAutoRefresh()
    }

    func restartAutoRefresh() {
        autoRefreshTask?.cancel()
        guard autoRefreshEnabled else { return }
        autoRefreshTask = Task {
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: UInt64(autoRefreshSeconds * 1_000_000_000))
                if Task.isCancelled { break }
                await runScan()
            }
        }
    }

    func exportURL(format: DeviceExportFormat) throws -> URL {
        let data = try DeviceExporter.data(devices: filteredDevices, format: format)
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("lanscout-devices.\(format.fileExtension)")
        try data.write(to: url, options: .atomic)
        return url
    }

    func saveController() {
        if let data = try? JSONEncoder().encode(controller) {
            UserDefaults.standard.set(data, forKey: defaultsKey)
        }
    }

    private func loadController() {
        guard let data = UserDefaults.standard.data(forKey: defaultsKey),
              let decoded = try? JSONDecoder().decode(AuthorizedControllerConfiguration.self, from: data) else {
            return
        }
        controller = decoded
    }

    private func runScan() async {
        isScanning = true
        errorMessage = nil
        interfaceInfo = LocalInterfaceDetector.detectPrimaryInterface()
        var options = DiscoveryOptions.iOS
        options.controller = controller.isConfigured ? controller : nil
        let snapshot = await engine.scan(options: options) { [weak self] progress in
            Task { @MainActor in
                self?.progress = progress
            }
        }
        devices = snapshot.devices
        interfaceInfo = snapshot.interface
        warnings = snapshot.warnings
        progress = snapshot.progress
        lastScanDate = Date()
        if snapshot.progress.phase == .failed {
            errorMessage = snapshot.progress.message
        }
        isScanning = false
    }
}
