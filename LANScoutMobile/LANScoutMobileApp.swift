import SwiftUI

@main
struct LANScoutMobileApp: App {
    @StateObject private var model = MobileScanViewModel()

    var body: some Scene {
        WindowGroup {
            MobileContentView()
                .environmentObject(model)
        }
    }
}
