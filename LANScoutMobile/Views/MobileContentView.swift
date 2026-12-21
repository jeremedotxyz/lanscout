import LANScoutCore
import SwiftUI

struct MobileContentView: View {
    @EnvironmentObject private var model: MobileScanViewModel
    @State private var selectedDevice: NetworkDevice?
    @State private var shareURL: URL?
    @State private var showShare = false

    var body: some View {
        NavigationStack {
            List {
                Section {
                    sandboxBanner
                    statusCard
                }
                Section {
                    categoryChips
                }
                Section("Devices") {
                    if model.filteredDevices.isEmpty {
                        ContentUnavailableView(
                            model.isScanning ? "Scanning…" : "No devices yet",
                            systemImage: "wifi",
                            description: Text("Allow Local Network access, then scan to discover Bonjour, SSDP, and reachable hosts.")
                        )
                    } else {
                        ForEach(model.filteredDevices) { device in
                            Button {
                                selectedDevice = device
                            } label: {
                                MobileDeviceRow(device: device)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
            .navigationTitle("LANScout")
            .searchable(text: $model.searchText, prompt: "Search devices")
            .toolbar { toolbar }
            .refreshable { model.startScan() }
            .onAppear {
                if model.devices.isEmpty { model.startScan() }
            }
            .sheet(item: $selectedDevice) { device in
                NavigationStack {
                    MobileDeviceDetailView(device: device)
                        .toolbar {
                            ToolbarItem(placement: .cancellationAction) {
                                Button("Done") { selectedDevice = nil }
                            }
                        }
                }
            }
            .sheet(isPresented: $model.showSettings) {
                MobileSettingsView()
                    .environmentObject(model)
            }
            .sheet(isPresented: $showShare) {
                if let shareURL {
                    ShareSheet(url: shareURL)
                }
            }
        }
    }

    private var sandboxBanner: some View {
        VStack(alignment: .leading, spacing: 6) {
            Label("iOS visibility limits", systemImage: "info.circle")
                .font(.subheadline.weight(.semibold))
            Text("iOS does not expose the ARP table, so MAC addresses appear only when a controller API or another permitted source provides them. Private Wi-Fi Address randomizes this device’s own MAC. LANScout stays within Local Network, Bonjour, SSDP, reverse DNS, and TCP reachability.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(.vertical, 4)
    }

    private var statusCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                VStack(alignment: .leading) {
                    Text(model.interfaceInfo?.cidrNotation ?? "Waiting for Wi-Fi")
                        .font(.headline)
                    Text(model.interfaceInfo.map { "\($0.name) · \($0.ipv4Address)" } ?? "Local Network permission may be required")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Text("\(model.onlineCount) online")
                    .font(.caption.weight(.semibold))
            }
            if model.isScanning {
                ProgressView(value: model.progress.fraction)
                Text(model.progress.phase.displayName)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            if let error = model.errorMessage {
                Text(error).font(.caption).foregroundStyle(.red)
            }
        }
    }

    private var categoryChips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack {
                chip("All", selected: model.selectedCategory == nil) { model.selectedCategory = nil }
                ForEach(DeviceCategory.allCases) { category in
                    chip(category.displayName, selected: model.selectedCategory == category) {
                        model.selectedCategory = category
                    }
                }
            }
        }
    }

    private func chip(_ title: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.caption.weight(.semibold))
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(selected ? Color.accentColor.opacity(0.2) : Color.secondary.opacity(0.12), in: Capsule())
        }
        .buttonStyle(.plain)
    }

    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        ToolbarItem(placement: .topBarLeading) {
            Button {
                model.showSettings = true
            } label: {
                Image(systemName: "gearshape")
            }
        }
        ToolbarItemGroup(placement: .topBarTrailing) {
            Button {
                model.startScan()
            } label: {
                Image(systemName: "arrow.clockwise")
            }
            .disabled(model.isScanning)

            Menu {
                Button("Share JSON") { share(.json) }
                Button("Share CSV") { share(.csv) }
                Button(model.autoRefreshEnabled ? "Stop auto-refresh" : "Auto-refresh") {
                    model.toggleAutoRefresh()
                }
            } label: {
                Image(systemName: "square.and.arrow.up")
            }
        }
    }

    private func share(_ format: DeviceExportFormat) {
        do {
            shareURL = try model.exportURL(format: format)
            showShare = true
        } catch {
            model.errorMessage = error.localizedDescription
        }
    }
}

struct MobileDeviceRow: View {
    let device: NetworkDevice

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: device.category.symbolName)
                .font(.title3)
                .foregroundStyle(device.isOnline ? Color.accentColor : .secondary)
                .frame(width: 28)
            VStack(alignment: .leading, spacing: 2) {
                Text(device.displayName).font(.headline)
                Text(device.subtitle).font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            Circle()
                .fill(device.isOnline ? Color.green : Color.secondary.opacity(0.4))
                .frame(width: 8, height: 8)
        }
        .padding(.vertical, 4)
    }
}

struct ShareSheet: UIViewControllerRepresentable {
    let url: URL

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: [url], applicationActivities: nil)
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}
