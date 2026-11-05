import Foundation
import SwiftUI
import AppKit

public enum AppTab: String, CaseIterable, Identifiable, Sendable {
    case devCaches = "Dev Caches"
    case applications = "Applications"
    case largeStorage = "Large Folders & Files"

    public var id: String { rawValue }

    public var iconName: String {
        switch self {
        case .devCaches: return "hammer.fill"
        case .applications: return "app.badge.fill"
        case .largeStorage: return "folder.badge.gearshape"
        }
    }
}

public enum CleanTier: String, CaseIterable, Identifiable, Codable, Sendable {
    case free = "Free"
    case cheap = "Cheap"
    case realLoss = "Real Loss"
    case protected = "Protected"

    public var id: String { rawValue }

    public var description: String {
        switch self {
        case .free:
            return "Rebuilds silently in the background with no user-visible loss."
        case .cheap:
            return "Rebuilds upon next use (e.g. slow first reconnect or lost crash logs)."
        case .realLoss:
            return "Contains app data or downloads. Requires explicit user consent."
        case .protected:
            return "Irreplaceable toolchains, archives, or backups. Never deleted."
        }
    }

    public var color: Color {
        switch self {
        case .free:
            return .green
        case .cheap:
            return .orange
        case .realLoss:
            return .red
        case .protected:
            return .blue
        }
    }

    public var badgeIcon: String {
        switch self {
        case .free:
            return "checkmark.shield.fill"
        case .cheap:
            return "exclamationmark.triangle.fill"
        case .realLoss:
            return "trash.fill"
        case .protected:
            return "lock.shield.fill"
        }
    }
}

public struct CleanItem: Identifiable, Sendable {
    public let id: UUID
    public let name: String
    public let path: String
    public let category: String
    public let tier: CleanTier
    public var sizeBytes: Int64
    public var isSelected: Bool
    public let isDeletable: Bool
    public let explanation: String
    public let rebuildNote: String
    public let iconName: String
    public let isSimctlAction: Bool
    public let simctlCommand: String?

    public init(
        id: UUID = UUID(),
        name: String,
        path: String,
        category: String,
        tier: CleanTier,
        sizeBytes: Int64 = 0,
        isSelected: Bool = false,
        isDeletable: Bool = true,
        explanation: String = "",
        rebuildNote: String = "",
        iconName: String = "folder.fill",
        isSimctlAction: Bool = false,
        simctlCommand: String? = nil
    ) {
        self.id = id
        self.name = name
        self.path = path
        self.category = category
        self.tier = tier
        self.sizeBytes = sizeBytes
        self.isSelected = isSelected
        self.isDeletable = isDeletable
        self.explanation = explanation
        self.rebuildNote = rebuildNote
        self.iconName = iconName
        self.isSimctlAction = isSimctlAction
        self.simctlCommand = simctlCommand
    }

    public var formattedSize: String {
        ByteCountFormatter.string(fromByteCount: sizeBytes, countStyle: .file)
    }
}

public struct AppItem: Identifiable, Sendable {
    public let id: UUID
    public let name: String
    public let bundleIdentifier: String
    public let version: String
    public let path: String
    public var sizeBytes: Int64
    public let lastModified: Date?
    public let isSystemApp: Bool
    public var isSelected: Bool

    public init(
        id: UUID = UUID(),
        name: String,
        bundleIdentifier: String = "",
        version: String = "",
        path: String,
        sizeBytes: Int64 = 0,
        lastModified: Date? = nil,
        isSystemApp: Bool = false,
        isSelected: Bool = false
    ) {
        self.id = id
        self.name = name
        self.bundleIdentifier = bundleIdentifier
        self.version = version
        self.path = path
        self.sizeBytes = sizeBytes
        self.lastModified = lastModified
        self.isSystemApp = isSystemApp
        self.isSelected = isSelected
    }

    public var formattedSize: String {
        ByteCountFormatter.string(fromByteCount: sizeBytes, countStyle: .file)
    }

    public var formattedDate: String {
        guard let lastModified else { return "Unknown" }
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .none
        return formatter.string(from: lastModified)
    }
}

public struct LargeStorageItem: Identifiable, Sendable {
    public let id: UUID
    public let name: String
    public let path: String
    public let isDirectory: Bool
    public var sizeBytes: Int64
    public let kindDescription: String
    public let lastModified: Date?
    public var isSelected: Bool

    public init(
        id: UUID = UUID(),
        name: String,
        path: String,
        isDirectory: Bool,
        sizeBytes: Int64 = 0,
        kindDescription: String = "",
        lastModified: Date? = nil,
        isSelected: Bool = false
    ) {
        self.id = id
        self.name = name
        self.path = path
        self.isDirectory = isDirectory
        self.sizeBytes = sizeBytes
        self.kindDescription = kindDescription
        self.lastModified = lastModified
        self.isSelected = isSelected
    }

    public var formattedSize: String {
        ByteCountFormatter.string(fromByteCount: sizeBytes, countStyle: .file)
    }

    public var formattedDate: String {
        guard let lastModified else { return "Unknown" }
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .none
        return formatter.string(from: lastModified)
    }

    public var iconName: String {
        if isDirectory {
            return "folder.fill"
        }
        let ext = (path as NSString).pathExtension.lowercased()
        switch ext {
        case "dmg", "iso":
            return "opticaldiscdrive.fill"
        case "pkg", "mpkg":
            return "shippingbox.fill"
        case "zip", "tar", "gz", "7z", "rar":
            return "archivebox.fill"
        case "apk", "aab":
            return "cube.fill"
        case "mov", "mp4", "m4v", "mkv", "avi":
            return "film.fill"
        case "mp3", "m4a", "wav", "flac":
            return "music.note"
        case "pdf":
            return "doc.richtext.fill"
        default:
            return "doc.fill"
        }
    }
}

public struct DiskVolumeInfo: Sendable {
    public var totalBytes: Int64 = 0
    public var freeBytes: Int64 = 0
    public var usedBytes: Int64 = 0
    public var volumeName: String = "Data"
    public var mountPoint: String = "/System/Volumes/Data"

    public var usagePercentage: Double {
        guard totalBytes > 0 else { return 0.0 }
        return Double(usedBytes) / Double(totalBytes)
    }

    public var formattedFree: String {
        ByteCountFormatter.string(fromByteCount: freeBytes, countStyle: .file)
    }

    public var formattedTotal: String {
        ByteCountFormatter.string(fromByteCount: totalBytes, countStyle: .file)
    }

    public var formattedUsed: String {
        ByteCountFormatter.string(fromByteCount: usedBytes, countStyle: .file)
    }
}
