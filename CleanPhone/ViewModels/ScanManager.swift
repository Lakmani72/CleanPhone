import Foundation
import SwiftUI
import Photos

@MainActor
class ScanManager: ObservableObject {
    @Published var scanProgress = ScanProgress()
    @Published var scanResult = ScanResult.empty
    @Published var isScanning = false
    @Published var selectedGroups: Set<UUID> = []
    @Published var recentlyDeleted: Int = 0
    @Published var totalSpaceFreed: Int64 = 0
    @Published var errorMessage: String?

    private let photoService = PhotoAnalysisService()
    private let videoService = VideoAnalysisService()
    private let fileService = FileAnalysisService()

    var totalSpaceFreedFormatted: String {
        let formatter = ByteCountFormatter()
        formatter.allowedUnits = [.useBytes, .useKB, .useMB, .useGB]
        formatter.countStyle = .file
        return formatter.string(fromByteCount: max(totalSpaceFreed, 0))
    }

    func runFullScan() async {
        guard !isScanning else { return }
        isScanning = true
        recentlyDeleted = 0
        errorMessage = nil

        do {
            scanProgress.phase = .scanningPhotos
            let photos = await scanDuplicatePhotos()

            scanProgress.phase = .scanningVideos
            let videos = await scanDuplicateVideos()

            scanProgress.phase = .scanningFiles
            let files = await scanDuplicateFiles()

            scanProgress.phase = .scanningCache
            let cache = await fileService.calculateCacheSize()

            scanResult = ScanResult(
                duplicatePhotos: photos,
                duplicateVideos: videos,
                duplicateFiles: files,
                cacheSize: cache,
                totalReclaimable: calculateTotalReclaimable(
                    photos: photos, videos: videos, files: files, cache: cache
                )
            )

            scanProgress.phase = .done
        } catch {
            errorMessage = error.localizedDescription
            scanProgress.phase = .error
        }

        isScanning = false
    }

    private func scanDuplicatePhotos() async -> [DuplicateGroup] {
        let assets = await photoService.fetchAllPhotos()
        guard assets.count > 0 else { return [] }

        return await photoService.findDuplicates(assets: assets) { [weak self] scanned, total in
            Task { @MainActor in
                self?.scanProgress.scannedItems = scanned
                self?.scanProgress.totalItems = total
            }
        }
    }

    private func scanDuplicateVideos() async -> [DuplicateGroup] {
        let assets = await videoService.fetchAllVideos()
        guard assets.count > 0 else { return [] }

        return await videoService.findDuplicates(assets: assets) { [weak self] scanned, total in
            Task { @MainActor in
                self?.scanProgress.scannedItems = scanned
                self?.scanProgress.totalItems = total
            }
        }
    }

    private func scanDuplicateFiles() async -> [DuplicateGroup] {
        let dirs = fileService.getScannableDirectories()
        guard !dirs.isEmpty else { return [] }

        return await fileService.scanForDuplicates(in: dirs) { [weak self] scanned, total in
            Task { @MainActor in
                self?.scanProgress.scannedItems = scanned
                self?.scanProgress.totalItems = total
            }
        }
    }

    func deleteSelectedPhotos(_ groups: [DuplicateGroup], keepNewest: Bool = true) async {
        var deletedCount = 0
        var freedSpace: Int64 = 0

        for group in groups {
            let sorted = group.items.sorted { $0.createdAt > $1.createdAt }
            let toDelete = keepNewest ? Array(sorted.dropFirst()) : Array(sorted.dropFirst(group.keepCount))

            let identifiers = toDelete.map { $0.url.lastPathComponent }
            let assets = PHAsset.fetchAssets(withLocalIdentifiers: identifiers, options: nil)

            var assetsToDelete: [PHAsset] = []
            assets.enumerateObjects { asset, _, _ in
                assetsToDelete.append(asset)
            }

            if !assetsToDelete.isEmpty {
                let success = await photoService.delete(assets: assetsToDelete)
                if success {
                    deletedCount += assetsToDelete.count
                    freedSpace += group.reclaimableSize
                }
            }
        }

        recentlyDeleted += deletedCount
        totalSpaceFreed += freedSpace
    }

    func deleteSelectedVideos(_ groups: [DuplicateGroup], keepNewest: Bool = true) async {
        var deletedCount = 0
        var freedSpace: Int64 = 0

        for group in groups {
            let sorted = group.items.sorted { $0.createdAt > $1.createdAt }
            let toDelete = keepNewest ? Array(sorted.dropFirst()) : Array(sorted.dropFirst(group.keepCount))

            let identifiers = toDelete.map { $0.url.lastPathComponent }
            let assets = PHAsset.fetchAssets(withLocalIdentifiers: identifiers, options: nil)

            var assetsToDelete: [PHAsset] = []
            assets.enumerateObjects { asset, _, _ in
                assetsToDelete.append(asset)
            }

            if !assetsToDelete.isEmpty {
                let success = await videoService.delete(assets: assetsToDelete)
                if success {
                    deletedCount += assetsToDelete.count
                    freedSpace += group.reclaimableSize
                }
            }
        }

        recentlyDeleted += deletedCount
        totalSpaceFreed += freedSpace
    }

    func deleteSelectedFiles(_ groups: [DuplicateGroup], keepNewest: Bool = true) async {
        var deletedCount = 0
        var freedSpace: Int64 = 0

        for group in groups {
            let sorted = group.items.sorted { $0.createdAt > $1.createdAt }
            let toDelete = keepNewest ? Array(sorted.dropFirst()) : Array(sorted.dropFirst(group.keepCount))

            for item in toDelete {
                if fileService.deleteFile(at: item.url) {
                    deletedCount += 1
                    freedSpace += item.fileSize
                }
            }
        }

        recentlyDeleted += deletedCount
        totalSpaceFreed += freedSpace
    }

    func clearAllCache() async -> Int64 {
        let freed = await fileService.clearCache()
        totalSpaceFreed += freed
        scanResult = ScanResult(
            duplicatePhotos: scanResult.duplicatePhotos,
            duplicateVideos: scanResult.duplicateVideos,
            duplicateFiles: scanResult.duplicateFiles,
            cacheSize: 0,
            totalReclaimable: calculateTotalReclaimable(
                photos: scanResult.duplicatePhotos,
                videos: scanResult.duplicateVideos,
                files: scanResult.duplicateFiles,
                cache: 0
            )
        )
        return freed
    }

    private func calculateTotalReclaimable(
        photos: [DuplicateGroup],
        videos: [DuplicateGroup],
        files: [DuplicateGroup],
        cache: Int64
    ) -> Int64 {
        let photoReclaim = photos.reduce(0) { $0 + $1.reclaimableSize }
        let videoReclaim = videos.reduce(0) { $0 + $1.reclaimableSize }
        let fileReclaim = files.reduce(0) { $0 + $1.reclaimableSize }
        return photoReclaim + videoReclaim + fileReclaim + cache
    }

    func reset() {
        scanProgress = ScanProgress()
        scanResult = ScanResult.empty
        isScanning = false
        selectedGroups = []
        recentlyDeleted = 0
        totalSpaceFreed = 0
        errorMessage = nil
    }
}

@MainActor
class PermissionsManager: ObservableObject {
    @Published var photoLibraryAccess = false
    @Published var showingPermissionAlert = false

    func requestPhotoLibraryAccess() {
        let status = PHPhotoLibrary.authorizationStatus(for: .readWrite)
        switch status {
        case .notDetermined:
            PHPhotoLibrary.requestAuthorization(for: .readWrite) { [weak self] status in
                DispatchQueue.main.async {
                    self?.photoLibraryAccess = status == .authorized || status == .limited
                    if !(status == .authorized || status == .limited) {
                        self?.showingPermissionAlert = true
                    }
                }
            }
        case .authorized, .limited:
            photoLibraryAccess = true
        case .denied, .restricted:
            showingPermissionAlert = true
        @unknown default:
            break
        }
    }

    func openSettings() {
        guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
        UIApplication.shared.open(url)
    }
}
