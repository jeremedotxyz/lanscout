import LANScoutCore
import SwiftUI

struct DeviceDetailView: View {
    let device: NetworkDevice

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                header
                infoGrid
                if !device.openPorts.isEmpty { portsSection }
                if !device.bonjourServices.isEmpty { bonjourSection }
                if let ssdp = device.ssdp { ssdpSection(ssdp) }
                if !device.txtMetadata.isEmpty { txtSection }
                notesSection
            }
            .padding(24)
            .frame(maxWidth: 820, alignment: .leading)
        }
        .navigationTitle(device.displayName)
    }

    private var header: some View {
        HStack(alignment: .center, spacing: 16) {
            Image(systemName: device.category.symbolName)
                .font(.system(size: 36))
                .foregroundStyle(Color.accentColor)
                .frame(width: 64, height: 64)
                .background(Color.accentColor.opacity(0.12), in: RoundedRectangle(cornerRadius: 16))
            VStack(alignment: .leading, spacing: 4) {
                Text(device.displayName).font(.largeTitle.weight(.semibold))
                Text(device.category.displayName).foregroundStyle(.secondary)
                HStack(spacing: 8) {
                    Label(device.isOnline ? "Online" : "Offline", systemImage: device.isOnline ? "checkmark.circle.fill" : "moon.zzz")
                        .foregroundStyle(device.isOnline ? .green : .secondary)
                    if let vendor = device.vendor {
                        Text(vendor).foregroundStyle(.secondary)
                    }
                }
                .font(.subheadline)
            }
            Spacer()
        }
    }

    private var infoGrid: some View {
        Grid(alignment: .leading, horizontalSpacing: 24, verticalSpacing: 10) {
            detailRow("IPv4", device.ipv4)
            detailRow("IPv6", device.ipv6Addresses.joined(separator: ", "))
            detailRow("MAC", device.macAddress)
            detailRow("Hostname", device.hostname)
            detailRow("First seen", device.firstSeen.formatted(date: .abbreviated, time: .standard))
            detailRow("Last seen", device.lastSeen.formatted(date: .abbreviated, time: .standard))
            detailRow("Sources", device.sources.map(\.rawValue).joined(separator: ", "))
        }
        .padding(16)
        .background(.quaternary.opacity(0.35), in: RoundedRectangle(cornerRadius: 12))
    }

    private var portsSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Open ports").font(.headline)
            FlowWrap(items: device.openPorts.map { "\($0) \(CommonServicePorts.label(for: $0))" })
        }
    }

    private var bonjourSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Bonjour services").font(.headline)
            ForEach(device.bonjourServices) { service in
                VStack(alignment: .leading, spacing: 2) {
                    Text(service.name).font(.subheadline.weight(.semibold))
                    Text("\(service.type) · \(service.ipv4Addresses.joined(separator: ", "))")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(.quaternary.opacity(0.3), in: RoundedRectangle(cornerRadius: 8))
            }
        }
    }

    private func ssdpSection(_ ssdp: SSDPDescription) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("SSDP / UPnP").font(.headline)
            Grid(alignment: .leading, horizontalSpacing: 24, verticalSpacing: 8) {
                detailRow("Friendly name", ssdp.friendlyName)
                detailRow("Manufacturer", ssdp.manufacturer)
                detailRow("Model", ssdp.modelName)
                detailRow("Device type", ssdp.deviceType)
                detailRow("Location", ssdp.location)
            }
        }
    }

    private var txtSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("TXT metadata").font(.headline)
            ForEach(device.txtMetadata.keys.sorted(), id: \.self) { key in
                HStack {
                    Text(key).font(.caption.monospaced()).foregroundStyle(.secondary)
                    Spacer()
                    Text(device.txtMetadata[key] ?? "").font(.caption.monospaced())
                }
            }
        }
    }

    private var notesSection: some View {
        Group {
            if !device.notes.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Notes").font(.headline)
                    ForEach(device.notes, id: \.self) { note in
                        Text(note).foregroundStyle(.secondary)
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func detailRow(_ label: String, _ value: String?) -> some View {
        if let value, !value.isEmpty {
            GridRow {
                Text(label).foregroundStyle(.secondary)
                Text(value).textSelection(.enabled)
            }
        }
    }
}

struct FlowWrap: View {
    let items: [String]

    var body: some View {
        HStack {
            ForEach(items, id: \.self) { item in
                Text(item)
                    .font(.caption.weight(.semibold))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Color.accentColor.opacity(0.12), in: Capsule())
            }
        }
    }
}
