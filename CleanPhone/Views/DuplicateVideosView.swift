import SwiftUI

struct DuplicateVideosView: View {
    @EnvironmentObject var scanManager: ScanManager
    @State private var selectedGroups = Set<UUID>()
    @State private var showDeleteConfirmation = false

    var body: some View {
        NavigationStack {
            Group {
                if scanManager.scanResult.duplicateVideos.isEmpty {
                    emptyState
                } else {
                    listContent
                }
            }
            .navigationTitle("Duplicate Videos")
            .toolbar {
                if !scanManager.scanResult.duplicateVideos.isEmpty {
                    ToolbarItem(placement: .topBarLeading) {
                        EditButton()
                    }
                    ToolbarItem(placement: .topBarTrailing) {
                        Button(selectedGroups.count == scanManager.scanResult.duplicateVideos.count ? "Deselect All" : "Select All") {
                            if selectedGroups.count == scanManager.scanResult.duplicateVideos.count {
                                selectedGroups = []
                            } else {
                                selectedGroups = Set(scanManager.scanResult.duplicateVideos.map { $0.id })
                            }
                        }
                    }
                }
            }
            .safeAreaInset(edge: .bottom) {
                if !selectedGroups.isEmpty {
                    bottomBar
                }
            }
            .alert("Delete Duplicates", isPresented: $showDeleteConfirmation) {
                Button("Delete Duplicates (Keep Newest)", role: .destructive) {
                    Task { await deleteSelected() }
                }
                Button("Cancel", role: .cancel) { }
            } message: {
                let selected = scanManager.scanResult.duplicateVideos.filter { selectedGroups.contains($0.id) }
                let totalSize = selected.reduce(0) { $0 + $1.reclaimableSize }
                Text("Delete \(selected.count) duplicate video groups? \(formatBytes(totalSize)) will be freed.")
            }
        }
    }

    private var emptyState: some View {
        ContentUnavailableView(
            "No Duplicate Videos",
            systemImage: "video.fill",
            description: Text(scanManager.isScanning ? "Scanning..." : "Run a scan to find duplicate videos.")
        )
    }

    private var listContent: some View {
        List(selection: $selectedGroups) {
            ForEach(scanManager.scanResult.duplicateVideos) { group in
                VideoGroupRow(group: group)
                    .tag(group.id)
            }
            .onDelete { offsets in
                let toDelete = offsets.map { scanManager.scanResult.duplicateVideos[$0] }
                Task { await scanManager.deleteSelectedVideos(toDelete) }
            }
        }
        .listStyle(.insetGrouped)
        .environment(\.editMode, .constant(selectedGroups.isEmpty ? .inactive : .active))
    }

    private var bottomBar: some View {
        HStack {
            let selected = scanManager.scanResult.duplicateVideos.filter { selectedGroups.contains($0.id) }
            let totalReclaim = selected.reduce(0) { $0 + $1.reclaimableSize }

            Image(systemName: "trash.fill")
                .foregroundStyle(.red)
            Text("\(selected.count) groups selected")
                .font(.subheadline)
                .foregroundStyle(.secondary)

            Spacer()

            Button(role: .destructive) {
                showDeleteConfirmation = true
            } label: {
                Text("Delete (\(formatBytes(totalReclaim)))")
                    .font(.subheadline.bold())
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
        .background(.ultraThinMaterial)
    }

    private func deleteSelected() async {
        let selected = scanManager.scanResult.duplicateVideos.filter { selectedGroups.contains($0.id) }
        await scanManager.deleteSelectedVideos(selected)
        selectedGroups = []
    }

    private func formatBytes(_ bytes: Int64) -> String {
        let formatter = ByteCountFormatter()
        formatter.allowedUnits = [.useBytes, .useKB, .useMB, .useGB]
        formatter.countStyle = .file
        return formatter.string(fromByteCount: max(bytes, 0))
    }
}

struct VideoGroupRow: View {
    let group: DuplicateGroup

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Image(systemName: "video.fill")
                    .foregroundStyle(.purple)
                Text("\(group.count) duplicate videos")
                    .font(.headline)
                Spacer()
                Text(group.totalSizeFormatted)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }

            HStack {
                Image(systemName: "clock")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text("From \(group.items.last?.createdAt ?? Date(), style: .date)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
                Label("Save \(formatBytes(group.reclaimableSize))", systemImage: "leaf")
                    .font(.caption.bold())
                    .foregroundStyle(.green)
            }
        }
        .padding(.vertical, 4)
    }

    private func formatBytes(_ bytes: Int64) -> String {
        let formatter = ByteCountFormatter()
        formatter.allowedUnits = [.useBytes, .useKB, .useMB, .useGB]
        formatter.countStyle = .file
        return formatter.string(fromByteCount: max(bytes, 0))
    }
}
