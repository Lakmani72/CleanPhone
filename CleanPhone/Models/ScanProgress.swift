import Foundation

enum ScanPhase: String {
    case idle = "Ready"
    case scanningPhotos = "Scanning Photos..."
    case scanningVideos = "Scanning Videos..."
    case scanningFiles = "Scanning Files..."
    case scanningCache = "Analyzing Cache..."
    case cleaning = "Cleaning..."
    case done = "Complete"
    case error = "Error"

    var progress: Double {
        switch self {
        case .idle: return 0
        case .scanningPhotos: return 0.2
        case .scanningVideos: return 0.4
        case .scanningFiles: return 0.6
        case .scanningCache: return 0.8
        case .cleaning: return 0.9
        case .done: return 1.0
        case .error: return 0
        }
    }
}

struct ScanProgress {
    var phase: ScanPhase = .idle
    var totalItems: Int = 0
    var scannedItems: Int = 0
    var foundIssues: Int = 0
    var estimatedTimeRemaining: TimeInterval = 0
}
