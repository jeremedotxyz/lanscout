import LANScoutCore
import SwiftUI

struct MacSettingsView: View {
    @EnvironmentObject private var model: ScanViewModel

    var body: some View {
        Form {
            Section("Scanning") {
                Slider(value: $model.autoRefreshSeconds, in: 15...120, step: 5) {
                    Text("Auto-refresh interval")
                }
                Text("Every \(Int(model.autoRefreshSeconds)) seconds")
                    .foregroundStyle(.secondary)
            }
            ControllerSettingsForm(controller: $model.controller) {
                model.saveController()
            }
        }
        .padding(20)
        .onDisappear { model.saveController() }
    }
}

struct ControllerSettingsForm: View {
    @Binding var controller: AuthorizedControllerConfiguration
    var onSave: () -> Void

    var body: some View {
        Section("Authorized controller API") {
            Toggle("Enable controller inventory", isOn: $controller.isEnabled)
            TextField("Display name", text: $controller.displayName)
            TextField("Base URL", text: $controller.baseURL)
            TextField("Path", text: $controller.path)
            TextField("Auth header name", text: $controller.authHeaderName)
            SecureField("Auth header value", text: $controller.authHeaderValue)
            Picker("JSON mapping", selection: mappingPreset) {
                Text("Generic devices[]").tag(MappingPreset.generic)
                Text("UniFi stat/sta").tag(MappingPreset.unifi)
                Text("Aruba clients[]").tag(MappingPreset.aruba)
            }
            Text("Use only an API you are authorized to administer. This does not bypass client isolation; it reads inventory the controller already collected.")
                .font(.caption)
                .foregroundStyle(.secondary)
            Button("Save controller settings", action: onSave)
        }
    }

    private var mappingPreset: Binding<MappingPreset> {
        Binding(
            get: {
                if controller.mapping == .unifiClients { return .unifi }
                if controller.mapping == .arubaClients { return .aruba }
                return .generic
            },
            set: { preset in
                switch preset {
                case .generic: controller.mapping = .generic
                case .unifi: controller.mapping = .unifiClients
                case .aruba: controller.mapping = .arubaClients
                }
            }
        )
    }
}

private enum MappingPreset: String, Hashable {
    case generic, unifi, aruba
}
