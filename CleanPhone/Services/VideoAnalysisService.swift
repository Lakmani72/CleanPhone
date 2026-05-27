import Foundation
import Photos
import UIKit
import AVFoundation

actor VideoAnalysisService {
    private let imageManager = PHCachingImageManager()
    private var continuationResumed = false

    func fetchAllVideos() -> PHFetchResult<PHAsset> {
        let options = PHFetchOptions()
        options.sortDescriptors = [NSSortDescriptor(key: "creationDate", ascending: false)]
        options.includeHiddenAssets = false
        return PHAsset.fetchAssets(with: .video, options: options)
    }

    func extractKeyFrameHash(for asset: PHAsset) async -> String? {
        continuationResumed = false
        let options = PHVideoRequestOptions()
        options.isNetworkAccessAllowed = true
        options.deliveryMode = .fastFormat

        return await withCheckedContinuation { continuation in
            imageManager.requestAVAsset(forVideo: asset, options: options) { avAsset, _, _ in
                guard !self.continuationResumed else { return }
                guard let avAsset = avAsset else {
                    self.continuationResumed = true
                    continuation.resume(returning: nil)
                    return
                }

                Task {
                    let hash = await self.hashVideoAsset(avAsset)
                    self.continuationResumed = true
                    continuation.resume(returning: hash)
                }
            }
        }
    }

    private func hashVideoAsset(_ asset: AVAsset) async -> String? {
        guard let videoTrack = asset.tracks(withMediaType: .video).first else { return nil }

        let duration = asset.duration.seconds
        guard duration > 0 else { return nil }

        let midPoint = CMTime(seconds: duration / 2, preferredTimescale: 600)
        let generator = AVAssetImageGenerator(asset: asset)
        generator.appliesPreferredTrackTransform = true
        generator.maximumSize = CGSize(width: 32, height: 32)
        generator.requestedTimeToleranceBefore = .positiveInfinity
        generator.requestedTimeToleranceAfter = .positiveInfinity

        do {
            let cgImage = try generator.copyCGImage(at: midPoint, actualTime: nil)
            return hashCGImage(cgImage)
        } catch {
            return nil
        }
    }

    private func hashCGImage(_ cgImage: CGImage) -> String {
        let width = 16
        let height = 16

        guard let context = CGContext(
            data: nil,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: width * 4,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return "" }

        context.draw(cgImage, in: CGRect(x: 0, y: 0, width: width, height: height))
        guard let pixelData = context.data else { return "" }

        let data = pixelData.bindMemory(to: UInt8.self, capacity: width * height * 4)
        var grayscale: [Double] = []

        for y in 0..<height {
            for x in 0..<width {
                let offset = (y * width + x) * 4
                grayscale.append((Double(data[offset]) + Double(data[offset + 1]) + Double(data[offset + 2])) / 3.0)
            }
        }

        let mean = grayscale.reduce(0, +) / Double(grayscale.count)
        return grayscale.map { $0 >= mean ? "1" : "0" }.joined()
    }

    func findDuplicates(
        assets: PHFetchResult<PHAsset>,
        onProgress: @escaping (Int, Int) -> Void
    ) async -> [DuplicateGroup] {
        var hashMap: [String: [PHAsset]] = [:]
        let total = max(assets.count, 1)
        var processed = 0

        for i in 0..<assets.count {
            let asset = assets.object(at: i)
            if let hash = await extractKeyFrameHash(for: asset) {
                hashMap[hash, default: []].append(asset)
            }
            processed += 1
            if processed % 3 == 0 {
                onProgress(processed, total)
            }
        }

        var groups: [DuplicateGroup] = []
        for (hash, groupAssets) in hashMap where groupAssets.count > 1 {
            var items: [DuplicateItem] = []
            for asset in groupAssets {
                let thumb = await thumbnail(for: asset)
                let size = await fileSize(for: asset)
                items.append(DuplicateItem(
                    groupId: hash,
                    url: URL(fileURLWithPath: asset.localIdentifier),
                    fileName: "VID_\(Int(asset.creationDate?.timeIntervalSince1970 ?? 0))",
                    fileSize: size,
                    fileSizeFormatted: formatBytes(size),
                    createdAt: asset.creationDate ?? Date(),
                    hash: hash,
                    thumbnail: thumb
                ))
            }
            let totalSize = items.reduce(0) { $0 + $1.fileSize }
            groups.append(DuplicateGroup(
                hash: hash,
                items: items,
                totalSize: totalSize,
                totalSizeFormatted: formatBytes(totalSize),
                count: items.count,
                type: .video
            ))
        }

        return groups.sorted { $0.count > $1.count }
    }

    private func fileSize(for asset: PHAsset) async -> Int64 {
        let resources = PHAssetResource.assetResources(for: asset)
        if let resource = resources.first {
            if let size = try? await withCheckedThrowingContinuation { (cont: CheckedContinuation<Int64, Error>) in
                let key = "fileSize"
                if let value = resource.value(forKey: key) as? Int64 {
                    cont.resume(returning: value)
                } else {
                    cont.resume(returning: Int64(asset.pixelWidth * asset.pixelHeight * 4 / 50))
                }
            } {
                return size
            }
        }
        return Int64(asset.pixelWidth * asset.pixelHeight * 4 / 50)
    }

    private func thumbnail(for asset: PHAsset) async -> UIImage? {
        let options = PHImageRequestOptions()
        options.isSynchronous = false
        options.deliveryMode = .fastFormat

        return await withCheckedContinuation { continuation in
            imageManager.requestImage(
                for: asset,
                targetSize: CGSize(width: 200, height: 200),
                contentMode: .aspectFill,
                options: options
            ) { image, _ in
                continuation.resume(returning: image)
            }
        }
    }

    func delete(assets: [PHAsset]) async -> Bool {
        return await withCheckedContinuation { continuation in
            PHPhotoLibrary.shared().performChanges {
                PHAssetChangeRequest.deleteAssets(assets as NSArray)
            } completionHandler: { success, _ in
                continuation.resume(returning: success)
            }
        }
    }

    private func formatBytes(_ bytes: Int64) -> String {
        let formatter = ByteCountFormatter()
        formatter.allowedUnits = [.useBytes, .useKB, .useMB, .useGB]
        formatter.countStyle = .file
        return formatter.string(fromByteCount: max(bytes, 0))
    }
}
