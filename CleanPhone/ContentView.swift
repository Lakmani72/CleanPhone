import SwiftUI

struct ContentView: View {
    var body: some View {
        TabView {
            DashboardView()
                .tabItem {
                    Label("Dashboard", systemImage: "gauge.medium")
                }

            DuplicatePhotosView()
                .tabItem {
                    Label("Photos", systemImage: "photo.on.rectangle")
                }

            DuplicateVideosView()
                .tabItem {
                    Label("Videos", systemImage: "video.fill")
                }

            DuplicateFilesView()
                .tabItem {
                    Label("Files", systemImage: "doc.on.doc")
                }

            CacheToolsView()
                .tabItem {
                    Label("Speed Up", systemImage: "bolt.fill")
                }
        }
        .tint(.green)
    }
}
