import LANScoutCore
import SwiftUI

struct MobileDeviceDetailView: View {
    let device: NetworkDevice

    var body: some View {
        List {
            Section {
                HStack(spacing: 12) {
                    Image(systemName: device.category.symbolName)
                        .font(.largeTitle)
                        .foregroundStyle(Color.accentColor)
                    VStack(alignment: .leading) {
                        Text(device.displayName).font(.title2.weight(.semibold))
                        Text(device.category.displayName).foregroundStyle(.secondary)
                        Text(device.isOnline ? "Online" : "Offline")
                            .foregroundStyle(device.isOnline ? .green : .secondary)
                    }
                }
            }
            Section("Network") {
                labeled("IPv4", device.ipv4)
                labeled("IPv6", device.ipv6Addresses.joined(separator: ", "))
                labeled("MAC", device.macAddress ?? "Unavailable on iOS without ARP or a controller API")
                labeled("Vendor", device.vendor)
                labeled("Hostname", device.hostname)
            }
            if !device.openPorts.isEmpty {
                Section("Open ports") {
                    ForEach(device.openPorts, id: \.self) { port in
                        Text("\(port)  \(CommonServicePorts.label(for: port))")
                    }
                }
            }
            if !device.bonjourServices.isEmpty {
                Section("Bonjour") {
                    ForEach(device.bonjourServices) { service in
                        VStack(alignment: .leading) {
                            Text(service.name)
                            Text(service.type).font(.caption).foregroundStyle(.secondary)
                        }
                    }
                }
            }
            if let ssdp = device.ssdp {
                Section("SSDP / UPnP") {
                    labeled("Name", ssdp.friendlyName)
                    labeled("Manufacturer", ssdp.manufacturer)
                    labeled("Model", ssdp.modelName)
                    labeled("Type", ssdp.deviceType)
                }
            }
            if !device.txtMetadata.isEmpty {
                Section("TXT metadata") {
                    ForEach(device.txtMetadata.keys.sorted(), id: \.self) { key in
                        labeled(key, device.txtMetadata[key])
                    }
                }
            }
            Section("History") {
                labeled("First seen", device.firstSeen.formatted())
                labeled("Last seen", device.lastSeen.formatted())
                labeled("Sources", device.sources.map(\.rawValue).joined(separator: ", "))
            }
        }
        .navigationTitle("Device")
        .navigationBarTitleDisplayMode(.inline)
    }

    @ViewBuilder
    private func labeled(_ title: String, _ value: String?) -> some View {
        if let value, !value.isEmpty {
            LabeledContent(title, value: value)
        }
    }
}
