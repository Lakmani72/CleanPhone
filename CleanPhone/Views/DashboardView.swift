import SwiftUI

struct DashboardView: View {
    @EnvironmentObject var scanManager: ScanManager
    @EnvironmentObject var permissionsManager: PermissionsManager
    @State private var animateScan = false

    private var totalStorage: Int64 {
        let attrs = try? FileManager.default.attributesOfFileSystem(forPath: NSHomeDirectory())
        return (attrs?[.systemSize] as? Int64) ?? 64_000_000_000
    }

    private var freeStorage: Int64 {
        let attrs = try? FileManager.default.attributesOfFileSystem(forPath: NSHomeDirectory())
        return (attrs?[.systemFreeSize] as? Int64) ?? 0
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    headerCard
                    if permissionsManager.photoLibraryAccess {
                        storageSummary
                        quickActions
                    }
                    if let error = scanManager.errorMessage {
                        errorCard(error)
                    }
                    if scanManager.isScanning {
                        scanProgressView
                    }
                    if scanManager.scanResult.totalReclaimable > 0 {
                        scanResultsSummary
                    }
                    if scanManager.totalSpaceFreed > 0 {
                        successCard
                    }
                }
                .padding()
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("CleanPhone")
            .alert("Permission Required", isPresented: $permissionsManager.showingPermissionAlert) {
                Button("Open Settings") { permissionsManager.openSettings() }
                Button("Later", role: .cancel) { }
            } message: {
                Text("Photo library access is needed to find duplicate photos and videos.")
            }
        }
    }

    private var headerCard: some View {
        VStack(spacing: 12) {
            Image(systemName: "sparkles.rectangle.stack")
                .font(.system(size: 48))
                .foregroundStyle(.green)
                .symbolEffect(.bounce, value: animateScan)

            Text("Clean & Speed Up")
                .font(.title2.bold())

            Text("Find duplicates, clear cache, and optimize your device")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)

            Button(action: {
                animateScan = true
                Task { await scanManager.runFullScan() }
            }) {
                HStack {
                    Image(systemName: "magnifyingglass")
                    Text(scanManager.isScanning ? "Scanning..." : "Start Full Scan")
                }
                .font(.headline)
                .foregroundStyle(.white)
                .padding(.horizontal, 32)
                .padding(.vertical, 14)
                .background(
                    scanManager.isScanning
                        ? AnyShapeStyle(Color.gray.gradient)
                        : AnyShapeStyle(Color.green.gradient)
                )
                .clipShape(Capsule())
            }
            .disabled(scanManager.isScanning)
            .padding(.top, 4)
        }
        .padding()
        .frame(maxWidth: .infinity)
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }

    private var storageSummary: some View {
        Group {
            if totalStorage > 0 {
                VStack(spacing: 12) {
                    HStack {
                        Label("Storage Overview", systemImage: "externaldrive.fill")
                            .font(.headline)
                        Spacer()
                    }

                    let used = totalStorage - freeStorage
                    let usedPercent = totalStorage > 0 ? Double(used) / Double(totalStorage) : 0
                    let reclaimGB = scanManager.scanResult.totalReclaimable > 0
                        ? Double(scanManager.scanResult.totalReclaimable) / 1_000_000_000
                        : 0

                    storageBar(usedPercent: usedPercent, total: totalStorage, free: freeStorage, reclaimGB: reclaimGB)

                    HStack {
                        statItem(value: "\(scanManager.scanResult.duplicatePhotos.count)", label: "Photo Groups", icon: "photo", color: .blue)
                        statItem(value: "\(scanManager.scanResult.duplicateVideos.count)", label: "Video Groups", icon: "video", color: .purple)
                        statItem(value: "\(scanManager.scanResult.duplicateFiles.count)", label: "File Groups", icon: "doc", color: .orange)
                    }
                }
                .padding()
                .background(Color(.secondarySystemGroupedBackground))
                .clipShape(RoundedRectangle(cornerRadius: 16))
            }
        }
    }

    private func storageBar(usedPercent: Double, total: Int64, free: Int64, reclaimGB: Double) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 4)
                        .fill(Color(.systemGray5))
                        .frame(height: 12)

                    RoundedRectangle(cornerRadius: 4)
                        .fill(storageColor(percent: usedPercent))
                        .frame(width: geo.size.width * min(usedPercent, 1), height: 12)
                }
            }
            .frame(height: 12)

            HStack {
                Text("Used: \(Int(usedPercent * 100))%")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
                if scanManager.scanResult.totalReclaimable > 0 {
                    Text("\(formatBytes(scanManager.scanResult.totalReclaimable)) reclaimable")
                        .font(.caption)
                        .foregroundStyle(.green)
                } else {
                    Text("\(formatBytes(free)) free")
                        .font(.caption)
                        .foregroundStyle(.green)
                }
            }
        }
    }

    private func storageColor(percent: Double) -> Color {
        switch percent {
        case 0..<0.6: return .green
        case 0.6..<0.8: return .yellow
        case 0.8..<0.9: return .orange
        default: return .red
        }
    }

    private func statItem(value: String, label: String, icon: String, color: Color) -> some View {
        VStack(spacing: 4) {
            Image(systemName: icon)
                .font(.title3)
                .foregroundStyle(color)
            Text(value)
                .font(.title3.bold())
            Text(label)
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
    }

    private var quickActions: some View {
        VStack(spacing: 12) {
            HStack {
                Label("Quick Actions", systemImage: "bolt.fill")
                    .font(.headline)
                Spacer()
            }

            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                quickActionButton(
                    title: "Clear Cache",
                    icon: "trash.fill",
                    color: .orange
                ) {
                    Task { await scanManager.clearAllCache() }
                }
                quickActionButton(
                    title: "Scan Photos",
                    icon: "photo.on.rectangle",
                    color: .blue
                ) {
                    Task { await scanManager.runFullScan() }
                }
                quickActionButton(
                    title: "Scan Files",
                    icon: "doc.on.doc",
                    color: .purple
                ) {
                    Task { await scanManager.runFullScan() }
                }
                quickActionButton(
                    title: "Reset",
                    icon: "arrow.counterclockwise",
                    color: .red
                ) {
                    scanManager.reset()
                }
            }
        }
        .padding()
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }

    private func quickActionButton(title: String, icon: String, color: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 8) {
                Image(systemName: icon)
                    .font(.title2)
                Text(title)
                    .font(.caption.bold())
            }
            .foregroundStyle(color)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 16)
            .background(color.opacity(0.1))
            .clipShape(RoundedRectangle(cornerRadius: 12))
        }
    }

    private var scanProgressView: some View {
        VStack(spacing: 12) {
            HStack {
                Label(scanManager.scanProgress.phase.rawValue, systemImage: "arrow.triangle.2.circlepath")
                    .font(.subheadline.bold())
                Spacer()
                Text(scannedCountLabel)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            ProgressView(value: progressValue)
                .tint(.green)
        }
        .padding()
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }

    private var progressValue: Double {
        switch scanManager.scanProgress.phase {
        case .idle, .done, .error: return 1
        case .scanningPhotos, .scanningVideos, .scanningFiles:
            guard scanManager.scanProgress.totalItems > 0 else { return 0.3 }
            return 0.1 + 0.5 * Double(scanManager.scanProgress.scannedItems) / Double(scanManager.scanProgress.totalItems)
        case .scanningCache: return 0.7
        case .cleaning: return 0.9
        }
    }

    private var scannedCountLabel: String {
        let scanned = scanManager.scanProgress.scannedItems
        let total = scanManager.scanProgress.totalItems
        if total > 0 {
            return "\(scanned) / \(total)"
        }
        return ""
    }

    private var scanResultsSummary: some View {
        VStack(spacing: 8) {
            HStack {
                Label("Scan Complete", systemImage: "checkmark.circle.fill")
                    .font(.headline)
                    .foregroundStyle(.green)
                Spacer()
            }

            if scanManager.scanResult.totalReclaimable > 0 {
                HStack {
                    Text("You can free up")
                    Text(formatBytes(scanManager.scanResult.totalReclaimable))
                        .font(.title2.bold())
                        .foregroundStyle(.green)
                }
            }

            Text("\(scanManager.scanResult.duplicatePhotos.count + scanManager.scanResult.duplicateVideos.count + scanManager.scanResult.duplicateFiles.count) duplicate groups found")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .padding()
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }

    private func errorCard(_ message: String) -> some View {
        HStack {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(.red)
                .font(.title2)
            VStack(alignment: .leading) {
                Text("Error")
                    .font(.headline)
                Text(message)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
        }
        .padding()
        .background(Color.red.opacity(0.1))
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }

    private var successCard: some View {
        HStack {
            Image(systemName: "leaf.fill")
                .foregroundStyle(.green)
                .font(.title2)
            VStack(alignment: .leading) {
                Text("Cleaned Up!")
                    .font(.headline)
                Text("\(scanManager.recentlyDeleted) items removed - \(scanManager.totalSpaceFreedFormatted) freed")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
        }
        .padding()
        .background(Color.green.opacity(0.1))
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .stroke(Color.green.opacity(0.3), lineWidth: 1)
        )
    }

    private func formatBytes(_ bytes: Int64) -> String {
        let formatter = ByteCountFormatter()
        formatter.allowedUnits = [.useBytes, .useKB, .useMB, .useGB]
        formatter.countStyle = .file
        return formatter.string(fromByteCount: max(bytes, 0))
    }
}
