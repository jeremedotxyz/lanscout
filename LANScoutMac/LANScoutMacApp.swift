import SwiftUI

@main
struct LANScoutMacApp: App {
    @StateObject private var model = ScanViewModel()

    var body: some Scene {
        WindowGroup {
            MacContentView()
                .environmentObject(model)
                .frame(minWidth: 980, minHeight: 640)
        }
        .defaultSize(width: 1180, height: 760)
        .commands {
            CommandGroup(after: .newItem) {
                Button("Scan Network") {
                    model.startScan()
                }
                .keyboardShortcut("r", modifiers: [.command])
            }
        }

        Settings {
            MacSettingsView()
                .environmentObject(model)
                .frame(width: 520, height: 560)
        }
    }
}
