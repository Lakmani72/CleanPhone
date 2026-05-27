import Foundation
import SwiftUI

struct DuplicateItem: Identifiable, Hashable {
    let id = UUID()
    let groupId: String
    let url: URL
    let fileName: String
    let fileSize: Int64
    let fileSizeFormatted: String
    let createdAt: Date
    let hash: String
    let thumbnail: UIImage?

    func hash(into hasher: inout Hasher) {
        hasher.combine(id)
    }

    static func == (lhs: DuplicateItem, rhs: DuplicateItem) -> Bool {
        lhs.id == rhs.id
    }
}

struct DuplicateGroup: Identifiable {
    let id = UUID()
    let hash: String
    let items: [DuplicateItem]
    let totalSize: Int64
    let totalSizeFormatted: String
    let count: Int
    let type: DuplicateType

    var keepCount: Int {
        max(1, count - 1)
    }

    var reclaimableSize: Int64 {
        totalSize - (totalSize / Int64(count))
    }
}

enum DuplicateType: String, CaseIterable {
    case photo = "Photos"
    case video = "Videos"
    case file = "Files"
    case cache = "Cache"

    var icon: String {
        switch self {
        case .photo: return "photo.on.rectangle"
        case .video: return "video.fill"
        case .file: return "doc.on.doc"
        case .cache: return "trash.fill"
        }
    }

    var color: Color {
        switch self {
        case .photo: return .blue
        case .video: return .purple
        case .file: return .orange
        case .cache: return .gray
        }
    }
}

struct ScanResult {
    let duplicatePhotos: [DuplicateGroup]
    let duplicateVideos: [DuplicateGroup]
    let duplicateFiles: [DuplicateGroup]
    let cacheSize: Int64
    let totalReclaimable: Int64

    static var empty: ScanResult {
        ScanResult(duplicatePhotos: [], duplicateVideos: [], duplicateFiles: [], cacheSize: 0, totalReclaimable: 0)
    }
}

struct CacheCategory: Identifiable {
    let id = UUID()
    let name: String
    let icon: String
    let size: Int64
    let sizeFormatted: String
    let deletable: Bool
}
