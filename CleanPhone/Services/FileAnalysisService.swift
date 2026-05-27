import Foundation
import CryptoKit

actor FileAnalysisService {
    private let fileManager = FileManager.default
    private let readChunkSize = 65536

    func getScannableDirectories() -> [URL] {
        var dirs: [URL] = []

        if let docDir = fileManager.urls(for: .documentDirectory, in: .userDomainMask).first {
            dirs.append(docDir)
        }

        let appSupportDir = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
        if let dir = appSupportDir {
            let downloads = dir.appendingPathComponent("Downloads")
            if fileManager.fileExists(atPath: downloads.path) {
                dirs.append(downloads)
            }
        }

        return dirs
    }

    func getAppDocumentsDirectory() -> URL {
        fileManager.urls(for: .documentDirectory, in: .userDomainMask).first!
    }

    func getAppCacheDirectory() -> URL {
        fileManager.urls(for: .cachesDirectory, in: .userDomainMask).first!
    }

    func getTemporaryDirectory() -> URL {
        fileManager.temporaryDirectory
    }

    func computeFileHash(url: URL) async -> String? {
        guard let handle = try? FileHandle(forReadingFrom: url) else { return nil }
        defer { try? handle.close() }

        var sha256 = SHA256()

        while autoreleasepool(invoking: {
            let data = handle.readData(ofLength: readChunkSize)
            if data.isEmpty { return false }
            sha256.update(data: data)
            return true
        }) {}

        let digest = sha256.finalize()
        return digest.map { String(format: "%02x", $0) }.joined()
    }

    func computeFileSize(url: URL) -> Int64 {
        guard let attrs = try? fileManager.attributesOfItem(atPath: url.path) else { return 0 }
        return attrs[.size] as? Int64 ?? 0
    }

    func scanForDuplicates(
        in directories: [URL],
        onProgress: @escaping (Int, Int) -> Void
    ) async -> [DuplicateGroup] {
        var allFiles: [(url: URL, hash: String)] = []
        var totalFiles = 0

        for dir in directories {
            totalFiles += countFiles(in: dir)
        }

        if totalFiles == 0 { return [] }

        var processed = 0

        for dirURL in directories {
            guard let enumerator = fileManager.enumerator(
                at: dirURL,
                includingPropertiesForKeys: [.fileSizeKey, .creationDateKey],
                options: [.skipsHiddenFiles, .skipsPackageDescendants]
            ) else { continue }

            while let fileURL = enumerator.nextObject() as? URL {
                var isDir: ObjCBool = false
                guard fileManager.fileExists(atPath: fileURL.path, isDirectory: &isDir), !isDir.boolValue else { continue }

                let size = computeFileSize(url: fileURL)
                if size < 256 || size > 500_000_000 { continue }

                if let hash = await computeFileHash(url: fileURL) {
                    allFiles.append((fileURL, hash))
                }

                processed += 1
                if processed % 10 == 0 {
                    onProgress(processed, totalFiles)
                }
            }
        }

        var hashMap: [String: [URL]] = [:]
        for (url, hash) in allFiles {
            hashMap[hash, default: []].append(url)
        }

        var groups: [DuplicateGroup] = []
        for (hash, urls) in hashMap where urls.count > 1 {
            var items: [DuplicateItem] = []
            for url in urls {
                let size = computeFileSize(url: url)
                let created = (try? fileManager.attributesOfItem(atPath: url.path))?[.creationDate] as? Date ?? Date()
                items.append(DuplicateItem(
                    groupId: hash,
                    url: url,
                    fileName: url.lastPathComponent,
                    fileSize: size,
                    fileSizeFormatted: formatBytes(size),
                    createdAt: created,
                    hash: hash,
                    thumbnail: nil
                ))
            }
            let totalSize = items.reduce(0) { $0 + $1.fileSize }
            groups.append(DuplicateGroup(
                hash: hash,
                items: items,
                totalSize: totalSize,
                totalSizeFormatted: formatBytes(totalSize),
                count: items.count,
                type: .file
            ))
        }

        return groups.sorted { $0.count > $1.count }
    }

    private func countFiles(in directory: URL) -> Int {
        guard let enumerator = fileManager.enumerator(
            at: directory,
            includingPropertiesForKeys: nil,
            options: [.skipsHiddenFiles, .skipsPackageDescendants]
        ) else { return 0 }

        var count = 0
        while let file = enumerator.nextObject() as? URL {
            var isDir: ObjCBool = false
            guard fileManager.fileExists(atPath: file.path, isDirectory: &isDir), !isDir.boolValue else { continue }
            let size = computeFileSize(url: file)
            if size >= 256 && size <= 500_000_000 {
                count += 1
            }
        }
        return count
    }

    func deleteFile(at url: URL) -> Bool {
        do {
            try fileManager.removeItem(at: url)
            return true
        } catch {
            return false
        }
    }

    func clearCache() -> Int64 {
        var freed: Int64 = 0
        let dirs = [getAppCacheDirectory(), getTemporaryDirectory()]

        for dir in dirs {
            guard let files = try? fileManager.contentsOfDirectory(
                at: dir,
                includingPropertiesForKeys: [.fileSizeKey],
                options: [.skipsHiddenFiles]
            ) else { continue }

            for fileURL in files {
                var isDir: ObjCBool = false
                guard fileManager.fileExists(atPath: fileURL.path, isDirectory: &isDir), !isDir.boolValue else {
                    try? fileManager.removeItem(at: fileURL)
                    continue
                }
                let size = computeFileSize(url: fileURL)
                if deleteFile(at: fileURL) {
                    freed += size
                }
            }
        }
        return freed
    }

    func calculateCacheSize() -> Int64 {
        var total: Int64 = 0
        let dirs = [getAppCacheDirectory(), getTemporaryDirectory()]

        for dir in dirs {
            guard let files = try? fileManager.contentsOfDirectory(
                at: dir,
                includingPropertiesForKeys: [.fileSizeKey],
                options: [.skipsHiddenFiles]
            ) else { continue }

            for fileURL in files {
                var isDir: ObjCBool = false
                guard fileManager.fileExists(atPath: fileURL.path, isDirectory: &isDir), !isDir.boolValue else { continue }
                total += computeFileSize(url: fileURL)
            }
        }
        return total
    }

    private func formatBytes(_ bytes: Int64) -> String {
        let formatter = ByteCountFormatter()
        formatter.allowedUnits = [.useBytes, .useKB, .useMB, .useGB]
        formatter.countStyle = .file
        return formatter.string(fromByteCount: max(bytes, 0))
    }
}

extension FileAnalysisService {
    func getCacheCategories() -> [CacheCategory] {
        return [
            CacheCategory(
                name: "App Cache",
                icon: "app.fill",
                size: calculateCacheSize(),
                sizeFormatted: formatBytes(calculateCacheSize()),
                deletable: true
            ),
        ]
    }
}
