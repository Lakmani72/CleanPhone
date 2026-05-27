import SwiftUI

@main
struct CleanPhoneApp: App {
    @StateObject private var scanManager = ScanManager()
    @StateObject private var permissionsManager = PermissionsManager()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(scanManager)
                .environmentObject(permissionsManager)
                .preferredColorScheme(.dark)
                .onAppear {
                    permissionsManager.requestPhotoLibraryAccess()
                }
        }
    }
}
