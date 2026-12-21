import LANScoutCore
import SwiftUI

struct MobileSettingsView: View {
    @EnvironmentObject private var model: MobileScanViewModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section("Scanning") {
                    Toggle("Auto-refresh", isOn: Binding(
                        get: { model.autoRefreshEnabled },
                        set: { _ in model.toggleAutoRefresh() }
                    ))
                    Stepper("Interval: \(Int(model.autoRefreshSeconds))s", value: $model.autoRefreshSeconds, in: 15...120, step: 5)
                }
                Section("Authorized controller API") {
                    Toggle("Enable controller inventory", isOn: $model.controller.isEnabled)
                    TextField("Display name", text: $model.controller.displayName)
                    TextField("Base URL", text: $model.controller.baseURL)
                        .textInputAutocapitalization(.never)
                        .keyboardType(.URL)
                    TextField("Path", text: $model.controller.path)
                        .textInputAutocapitalization(.never)
                    TextField("Auth header name", text: $model.controller.authHeaderName)
                        .textInputAutocapitalization(.never)
                    SecureField("Auth header value", text: $model.controller.authHeaderValue)
                    Picker("JSON mapping", selection: mappingPreset) {
                        Text("Generic").tag("generic")
                        Text("UniFi").tag("unifi")
                        Text("Aruba").tag("aruba")
                    }
                    Text("Connect only to a controller you administer. Isolated campus Wi-Fi can hide peers from Bonjour and probes; an authorized inventory API is the legitimate way to see those clients.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Section("What iOS can see") {
                    Text("Bonjour services, SSDP replies, reverse DNS, and TCP reachability on the local subnet. MAC addresses and vendor names require a controller API because iOS does not allow reading the ARP table.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Settings")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        model.saveController()
                        dismiss()
                    }
                }
            }
        }
    }

    private var mappingPreset: Binding<String> {
        Binding(
            get: {
                if model.controller.mapping == .unifiClients { return "unifi" }
                if model.controller.mapping == .arubaClients { return "aruba" }
                return "generic"
            },
            set: { value in
                switch value {
                case "unifi": model.controller.mapping = .unifiClients
                case "aruba": model.controller.mapping = .arubaClients
                default: model.controller.mapping = .generic
                }
            }
        )
    }
}
