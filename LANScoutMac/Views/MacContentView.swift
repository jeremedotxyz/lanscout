import LANScoutCore
import SwiftUI
import UniformTypeIdentifiers

struct MacContentView: View {
    @EnvironmentObject private var model: ScanViewModel
    @State private var exportDocument: ExportDocument?
    @State private var isExporting = false
    @State private var exportFormat: DeviceExportFormat = .json

    var body: some View {
        NavigationSplitView {
            sidebar
        } detail: {
            if let device = model.selectedDevice {
                DeviceDetailView(device: device)
            } else {
                ContentUnavailableView(
                    "No Device Selected",
                    systemImage: "wifi.router",
                    description: Text("Scan the local network, then choose a device to inspect addresses, services, and classification.")
                )
            }
        }
        .navigationSplitViewStyle(.balanced)
        .toolbar { toolbar }
        .onAppear {
            if model.devices.isEmpty {
                model.startScan()
            }
        }
        .fileExporter(
            isPresented: $isExporting,
            document: exportDocument,
            contentType: exportFormat == .json ? .json : .commaSeparatedText,
            defaultFilename: "lanscout-devices.\(exportFormat.fileExtension)"
        ) { _ in }
    }

    private var sidebar: some View {
        VStack(spacing: 0) {
            ScanStatusHeader()
            CategoryFilterBar()
            List(selection: $model.selectedDeviceID) {
                ForEach(model.filteredDevices) { device in
                    DeviceRowView(device: device)
                        .tag(device.id)
                }
            }
            .listStyle(.sidebar)
        }
        .navigationTitle("LANScout")
        .searchable(text: $model.searchText, prompt: "Search name, IP, MAC, vendor")
    }

    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        ToolbarItemGroup {
            Button {
                model.startScan()
            } label: {
                Label(model.isScanning ? "Scanning…" : "Scan", systemImage: "arrow.clockwise")
            }
            .disabled(model.isScanning)

            Toggle(isOn: Binding(
                get: { model.autoRefreshEnabled },
                set: { _ in model.toggleAutoRefresh() }
            )) {
                Label("Auto", systemImage: "timer")
            }
            .toggleStyle(.button)

            Menu("Export") {
                Button("JSON") { beginExport(.json) }
                Button("CSV") { beginExport(.csv) }
            }
        }
    }

    private func beginExport(_ format: DeviceExportFormat) {
        do {
            let data = try model.export(format: format)
            exportFormat = format
            exportDocument = ExportDocument(data: data, format: format)
            isExporting = true
        } catch {
            model.errorMessage = error.localizedDescription
        }
    }
}

struct ScanStatusHeader: View {
    @EnvironmentObject private var model: ScanViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(model.interfaceInfo?.cidrNotation ?? "No interface")
                        .font(.headline)
                    Text(interfaceCaption)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Text("\(model.onlineCount) online")
                    .font(.caption.weight(.semibold))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(.green.opacity(0.15), in: Capsule())
            }
            if model.isScanning {
                ProgressView(value: model.progress.fraction)
                Text(model.progress.phase.displayName)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else if let last = model.lastScanDate {
                Text("Last scan \(last.formatted(date: .omitted, time: .standard))")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            if let error = model.errorMessage {
                Text(error).font(.caption).foregroundStyle(.red)
            }
        }
        .padding(12)
    }

    private var interfaceCaption: String {
        guard let iface = model.interfaceInfo else { return "Connect to Wi-Fi to scan" }
        return "\(iface.name) · \(iface.ipv4Address) · /\(iface.cidrPrefix)"
    }
}

struct CategoryFilterBar: View {
    @EnvironmentObject private var model: ScanViewModel

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                FilterChip(title: "All", selected: model.selectedCategory == nil) {
                    model.selectedCategory = nil
                }
                ForEach(DeviceCategory.allCases) { category in
                    FilterChip(title: category.displayName, selected: model.selectedCategory == category) {
                        model.selectedCategory = category
                    }
                }
            }
            .padding(.horizontal, 12)
            .padding(.bottom, 8)
        }
    }
}

struct FilterChip: View {
    let title: String
    let selected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.caption.weight(.semibold))
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(selected ? Color.accentColor.opacity(0.2) : Color.secondary.opacity(0.12), in: Capsule())
        }
        .buttonStyle(.plain)
    }
}

struct DeviceRowView: View {
    let device: NetworkDevice

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: device.category.symbolName)
                .font(.title3)
                .frame(width: 28)
                .foregroundStyle(device.isOnline ? Color.accentColor : .secondary)
            VStack(alignment: .leading, spacing: 2) {
                Text(device.displayName)
                    .font(.headline)
                    .lineLimit(1)
                Text(device.subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            Spacer()
            Circle()
                .fill(device.isOnline ? Color.green : Color.secondary.opacity(0.4))
                .frame(width: 8, height: 8)
        }
        .padding(.vertical, 4)
        .opacity(device.isOnline ? 1 : 0.65)
    }
}

struct ExportDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.json, .commaSeparatedText] }
    var data: Data
    var format: DeviceExportFormat

    init(data: Data, format: DeviceExportFormat) {
        self.data = data
        self.format = format
    }

    init(configuration: ReadConfiguration) throws {
        data = configuration.file.regularFileContents ?? Data()
        format = .json
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}
