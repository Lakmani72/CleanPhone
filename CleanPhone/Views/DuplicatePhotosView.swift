import SwiftUI

struct DuplicatePhotosView: View {
    @EnvironmentObject var scanManager: ScanManager
    @State private var selectedGroups = Set<UUID>()
    @State private var showDeleteConfirmation = false
    @State private var isDeleting = false

    var body: some View {
        NavigationStack {
            Group {
                if scanManager.scanResult.duplicatePhotos.isEmpty {
                    emptyState
                } else {
                    listContent
                }
            }
            .navigationTitle("Duplicate Photos")
            .toolbar {
                if !scanManager.scanResult.duplicatePhotos.isEmpty {
                    ToolbarItem(placement: .topBarLeading) {
                        EditButton()
                    }
                    ToolbarItem(placement: .topBarTrailing) {
                        Button(selectedGroups.count == scanManager.scanResult.duplicatePhotos.count ? "Deselect All" : "Select All") {
                            if selectedGroups.count == scanManager.scanResult.duplicatePhotos.count {
                                selectedGroups = []
                            } else {
                                selectedGroups = Set(scanManager.scanResult.duplicatePhotos.map { $0.id })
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
                let selected = scanManager.scanResult.duplicatePhotos.filter { selectedGroups.contains($0.id) }
                let totalSize = selected.reduce(0) { $0 + $1.reclaimableSize }
                Text("Delete \(selected.count) duplicate groups? \(formatBytes(totalSize)) will be freed.")
            }
            .overlay {
                if isDeleting {
                    ProgressView("Deleting...")
                        .padding()
                        .background(Color(.systemBackground).opacity(0.8))
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                }
            }
        }
    }

    private var emptyState: some View {
        ContentUnavailableView(
            "No Duplicate Photos",
            systemImage: "photo.on.rectangle",
            description: Text(scanManager.isScanning ? "Scanning your photo library..." : "Run a scan to find duplicate photos.")
        )
    }

    private var listContent: some View {
        List(selection: $selectedGroups) {
            ForEach(scanManager.scanResult.duplicatePhotos) { group in
                DuplicateGroupRow(group: group)
                    .tag(group.id)
            }
            .onDelete { offsets in
                let toDelete = offsets.map { scanManager.scanResult.duplicatePhotos[$0] }
                Task { await scanManager.deleteSelectedPhotos(toDelete) }
            }
        }
        .listStyle(.insetGrouped)
        .environment(\.editMode, .constant(selectedGroups.isEmpty ? .inactive : .active))
    }

    private var bottomBar: some View {
        HStack {
            let selected = scanManager.scanResult.duplicatePhotos.filter { selectedGroups.contains($0.id) }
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
        isDeleting = true
        let selected = scanManager.scanResult.duplicatePhotos.filter { selectedGroups.contains($0.id) }
        await scanManager.deleteSelectedPhotos(selected)
        selectedGroups = []
        isDeleting = false
    }

    private func formatBytes(_ bytes: Int64) -> String {
        let formatter = ByteCountFormatter()
        formatter.allowedUnits = [.useBytes, .useKB, .useMB, .useGB]
        formatter.countStyle = .file
        return formatter.string(fromByteCount: max(bytes, 0))
    }
}

struct DuplicateGroupRow: View {
    let group: DuplicateGroup

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Image(systemName: group.type.icon)
                    .foregroundStyle(group.type.color)
                Text("\(group.count) duplicates")
                    .font(.headline)
                Spacer()
                Text(group.totalSizeFormatted)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach(group.items) { item in
                        if let thumbnail = item.thumbnail {
                            Image(uiImage: thumbnail)
                                .resizable()
                                .frame(width: 60, height: 60)
                                .clipShape(RoundedRectangle(cornerRadius: 6))
                        } else {
                            RoundedRectangle(cornerRadius: 6)
                                .fill(Color(.systemGray5))
                                .frame(width: 60, height: 60)
                                .overlay {
                                    Image(systemName: "photo")
                                        .foregroundStyle(.secondary)
                                }
                        }
                    }
                }
            }

            HStack {
                Label("Keep 1, remove \(group.count - 1)", systemImage: "leaf")
                    .font(.caption)
                    .foregroundStyle(.green)
                Spacer()
                Text("Save \(formatBytes(group.reclaimableSize))")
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
