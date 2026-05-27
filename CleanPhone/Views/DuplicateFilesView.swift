import SwiftUI

struct DuplicateFilesView: View {
    @EnvironmentObject var scanManager: ScanManager
    @State private var selectedGroups = Set<UUID>()
    @State private var showDeleteConfirmation = false

    var body: some View {
        NavigationStack {
            Group {
                if scanManager.scanResult.duplicateFiles.isEmpty {
                    emptyState
                } else {
                    listContent
                }
            }
            .navigationTitle("Duplicate Files")
            .toolbar {
                if !scanManager.scanResult.duplicateFiles.isEmpty {
                    ToolbarItem(placement: .topBarLeading) {
                        EditButton()
                    }
                    ToolbarItem(placement: .topBarTrailing) {
                        Button(selectedGroups.count == scanManager.scanResult.duplicateFiles.count ? "Deselect All" : "Select All") {
                            if selectedGroups.count == scanManager.scanResult.duplicateFiles.count {
                                selectedGroups = []
                            } else {
                                selectedGroups = Set(scanManager.scanResult.duplicateFiles.map { $0.id })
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
                let selected = scanManager.scanResult.duplicateFiles.filter { selectedGroups.contains($0.id) }
                let totalSize = selected.reduce(0) { $0 + $1.reclaimableSize }
                Text("Delete \(selected.count) duplicate file groups? \(formatBytes(totalSize)) will be freed.")
            }
        }
    }

    private var emptyState: some View {
        ContentUnavailableView(
            "No Duplicate Files",
            systemImage: "doc.on.doc",
            description: Text(scanManager.isScanning ? "Scanning..." : "Run a scan to find duplicate files.")
        )
    }

    private var listContent: some View {
        List(selection: $selectedGroups) {
            ForEach(scanManager.scanResult.duplicateFiles) { group in
                FileGroupRow(group: group)
                    .tag(group.id)
            }
            .onDelete { offsets in
                let toDelete = offsets.map { scanManager.scanResult.duplicateFiles[$0] }
                Task { await scanManager.deleteSelectedFiles(toDelete) }
            }
        }
        .listStyle(.insetGrouped)
        .environment(\.editMode, .constant(selectedGroups.isEmpty ? .inactive : .active))
    }

    private var bottomBar: some View {
        HStack {
            let selected = scanManager.scanResult.duplicateFiles.filter { selectedGroups.contains($0.id) }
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
        let selected = scanManager.scanResult.duplicateFiles.filter { selectedGroups.contains($0.id) }
        await scanManager.deleteSelectedFiles(selected)
        selectedGroups = []
    }

    private func formatBytes(_ bytes: Int64) -> String {
        let formatter = ByteCountFormatter()
        formatter.allowedUnits = [.useBytes, .useKB, .useMB, .useGB]
        formatter.countStyle = .file
        return formatter.string(fromByteCount: max(bytes, 0))
    }
}

struct FileGroupRow: View {
    let group: DuplicateGroup

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Image(systemName: "doc.on.doc")
                    .foregroundStyle(.orange)
                Text("\(group.count) duplicate files")
                    .font(.headline)
                Spacer()
                Text(group.totalSizeFormatted)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }

            ForEach(group.items.prefix(3)) { item in
                HStack {
                    Image(systemName: "doc.text")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text(item.fileName)
                        .font(.caption)
                        .lineLimit(1)
                    Spacer()
                    Text(item.fileSizeFormatted)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
                .padding(.leading, 8)
            }

            if group.items.count > 3 {
                Text("+ \(group.items.count - 3) more...")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .padding(.leading, 8)
            }

            HStack {
                Label("Save \(formatBytes(group.reclaimableSize))", systemImage: "leaf")
                    .font(.caption.bold())
                    .foregroundStyle(.green)
                Spacer()
                let locations = Set(group.items.map { $0.url.deletingLastPathComponent().lastPathComponent })
                Text("Locations: \(locations.sorted().joined(separator: ", "))")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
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
