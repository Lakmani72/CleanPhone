import SwiftUI

struct CacheToolsView: View {
    @EnvironmentObject var scanManager: ScanManager
    @State private var isClearing = false
    @State private var showResult = false
    @State private var freedBytes: Int64 = 0

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    headerSection
                    cacheCategories
                    speedUpTips
                    deviceInfo
                }
                .padding()
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Speed Up")
            .alert("Cache Cleared!", isPresented: $showResult) {
                Button("Done", role: .cancel) { }
            } message: {
                Text("Freed \(formatBytes(freedBytes)) of cache and temporary files.")
            }
        }
    }

    private var headerSection: some View {
        VStack(spacing: 12) {
            Image(systemName: "bolt.circle.fill")
                .font(.system(size: 56))
                .foregroundStyle(.green)
                .symbolEffect(.bounce, value: isClearing)

            Text("Clean & Speed Up")
                .font(.title2.bold())

            Text("Clear app cache, temporary files, and optimize performance")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)

            if scanManager.scanResult.cacheSize > 0 {
                HStack {
                    Image(systemName: "trash.fill")
                        .foregroundStyle(.orange)
                    Text("\(formatBytes(scanManager.scanResult.cacheSize)) in cache")
                        .font(.headline)
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 8)
                .background(Color.orange.opacity(0.1))
                .clipShape(Capsule())
            }

            Button(action: { Task { await clearCache() } }) {
                HStack {
                    Image(systemName: isClearing ? "arrow.triangle.2.circlepath" : "trash.fill")
                        .rotationEffect(isClearing ? .degrees(360) : .degrees(0))
                    Text(isClearing ? "Clearing..." : "Clear All Cache")
                }
                .font(.headline)
                .foregroundStyle(.white)
                .padding(.horizontal, 32)
                .padding(.vertical, 14)
                .background(
                    isClearing
                        ? AnyShapeStyle(Color.gray.gradient)
                        : AnyShapeStyle(Color.green.gradient)
                )
                .clipShape(Capsule())
            }
            .disabled(isClearing)
        }
        .padding()
        .frame(maxWidth: .infinity)
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }

    private var cacheCategories: some View {
        VStack(spacing: 12) {
            HStack {
                Label("Cache Breakdown", systemImage: "chart.bar.fill")
                    .font(.headline)
                Spacer()
            }

            cacheRow(name: "App Cache", icon: "app.fill", color: .blue, size: scanManager.scanResult.cacheSize / 2)
            Divider()
            cacheRow(name: "Temporary Files", icon: "clock.arrow.circlepath", color: .orange, size: scanManager.scanResult.cacheSize / 2)
            Divider()
            cacheRow(name: "Total", icon: "sum", color: .green, size: scanManager.scanResult.cacheSize, bold: true)
        }
        .padding()
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }

    private func cacheRow(name: String, icon: String, color: Color, size: Int64, bold: Bool = false) -> some View {
        HStack {
            Image(systemName: icon)
                .foregroundStyle(color)
                .font(.subheadline)
            Text(name)
                .font(bold ? .headline : .subheadline)
                .fontWeight(bold ? .bold : .regular)
            Spacer()
            Text(formatBytes(size))
                .font(bold ? .headline.bold() : .subheadline)
                .foregroundStyle(bold ? .primary : .secondary)
        }
    }

    private var speedUpTips: some View {
        VStack(spacing: 12) {
            HStack {
                Label("Tips to Speed Up", systemImage: "lightbulb.fill")
                    .font(.headline)
                Spacer()
            }

            tipRow(icon: "photo.on.rectangle", title: "Delete Duplicate Photos", detail: "Clean up identical or near-identical photos", color: .blue)
            tipRow(icon: "video.fill", title: "Remove Duplicate Videos", detail: "Free up space from repeated video clips", color: .purple)
            tipRow(icon: "doc.on.doc", title: "Clean Duplicate Files", detail: "Remove duplicate documents and downloads", color: .orange)
            tipRow(icon: "trash.fill", title: "Clear App Cache", detail: "Remove temporary and cached data", color: .green)
            tipRow(icon: "square.and.arrow.down", title: "Offload Unused Apps", detail: "Settings > General > iPhone Storage", color: .gray)
            tipRow(icon: "message.fill", title: "Clean Message Attachments", detail: "Delete old photos and videos from messages", color: .teal)
        }
        .padding()
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }

    private func tipRow(icon: String, title: String, detail: String, color: Color) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .foregroundStyle(color)
                .font(.title3)
                .frame(width: 28)

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.subheadline.bold())
                Text(detail)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer()
        }
    }

    private var deviceInfo: some View {
        VStack(spacing: 8) {
            HStack {
                Label("Device Info", systemImage: "iphone")
                    .font(.headline)
                Spacer()
            }

            let total = totalDeviceStorage()
            let free = freeDeviceStorage()
            let used = total - free
            let usedPercent = total > 0 ? Double(used) / Double(total) : 0

            storageBar(usedPercent: usedPercent, total: total, used: used, free: free)
        }
        .padding()
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }

    private func storageBar(usedPercent: Double, total: Int64, used: Int64, free: Int64) -> some View {
        VStack(spacing: 8) {
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 6)
                        .fill(Color(.systemGray5))
                        .frame(height: 20)
                    RoundedRectangle(cornerRadius: 6)
                        .fill(storageColor(percent: usedPercent))
                        .frame(width: geo.size.width * usedPercent, height: 20)
                }
            }
            .frame(height: 20)

            HStack {
                Label("Used: \(formatBytes(used))", systemImage: "internaldrive.fill")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
                Label("Free: \(formatBytes(free))", systemImage: "checkmark.circle")
                    .font(.caption)
                    .foregroundStyle(.green)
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

    private func totalDeviceStorage() -> Int64 {
        guard let attrs = try? FileManager.default.attributesOfFileSystem(forPath: NSHomeDirectory()) else { return 0 }
        return (attrs[.systemSize] as? Int64) ?? 0
    }

    private func freeDeviceStorage() -> Int64 {
        guard let attrs = try? FileManager.default.attributesOfFileSystem(forPath: NSHomeDirectory()) else { return 0 }
        return (attrs[.systemFreeSize] as? Int64) ?? 0
    }

    private func clearCache() async {
        isClearing = true
        freedBytes = await scanManager.clearAllCache()
        isClearing = false
        showResult = true
    }

    private func formatBytes(_ bytes: Int64) -> String {
        let formatter = ByteCountFormatter()
        formatter.allowedUnits = [.useBytes, .useKB, .useMB, .useGB]
        formatter.countStyle = .file
        return formatter.string(fromByteCount: max(bytes, 0))
    }
}
