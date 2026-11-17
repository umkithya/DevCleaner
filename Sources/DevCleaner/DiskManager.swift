import Foundation
import AppKit

public struct DiskManager: Sendable {
    public static let shared = DiskManager()

    public init() {}

    /// Retrieves real volume metrics from the macOS Data volume (/System/Volumes/Data)
    public func fetchVolumeInfo() -> DiskVolumeInfo {
        var info = DiskVolumeInfo()
        let url = URL(fileURLWithPath: "/System/Volumes/Data")
        
        do {
            let values = try url.resourceValues(forKeys: [
                .volumeTotalCapacityKey,
                .volumeAvailableCapacityForImportantUsageKey,
                .volumeLocalizedNameKey
            ])
            
            let total = Int64(values.volumeTotalCapacity ?? 0)
            let free = values.volumeAvailableCapacityForImportantUsage ?? 0
            let used = max(0, total - free)
            
            info.totalBytes = total
            info.freeBytes = free
            info.usedBytes = used
            info.volumeName = values.volumeLocalizedName ?? "Macintosh HD - Data"
            info.mountPoint = "/System/Volumes/Data"
        } catch {
            var stats = statfs()
            if statfs("/System/Volumes/Data", &stats) == 0 {
                let blockSize = Int64(stats.f_bsize)
                let total = Int64(stats.f_blocks) * blockSize
                let free = Int64(stats.f_bavail) * blockSize
                let used = max(0, total - free)
                info.totalBytes = total
                info.freeBytes = free
                info.usedBytes = used
            }
        }
        return info
    }

    /// Calculates directory or file size in bytes
    public func calculateSize(at path: String) -> Int64 {
        let expanded = (path as NSString).expandingTildeInPath
        let url = URL(fileURLWithPath: expanded)

        var isDir: ObjCBool = false
        guard FileManager.default.fileExists(atPath: expanded, isDirectory: &isDir) else {
            return 0
        }

        if !isDir.boolValue {
            let attrs = try? FileManager.default.attributesOfItem(atPath: expanded)
            return (attrs?[.size] as? Int64) ?? 0
        }

        var totalSize: Int64 = 0
        let resourceKeys: Set<URLResourceKey> = [.totalFileAllocatedSizeKey, .fileSizeKey, .isRegularFileKey]
        
        guard let enumerator = FileManager.default.enumerator(
            at: url,
            includingPropertiesForKeys: Array(resourceKeys),
            options: [.skipsHiddenFiles],
            errorHandler: nil
        ) else {
            return 0
        }

        for case let fileURL as URL in enumerator {
            guard let values = try? fileURL.resourceValues(forKeys: resourceKeys),
                  values.isRegularFile == true else {
                continue
            }
            totalSize += Int64(values.totalFileAllocatedSize ?? values.fileSize ?? 0)
        }

        return totalSize
    }

    /// Safely moves a file or directory to macOS Trash (reversible)
    public func moveToTrash(at path: String) throws {
        let expanded = (path as NSString).expandingTildeInPath
        let url = URL(fileURLWithPath: expanded)
        try FileManager.default.trashItem(at: url, resultingItemURL: nil)
    }

    /// Reveals a path in Finder
    @MainActor
    public func revealInFinder(at path: String) {
        if path == "TELEGRAM_MEDIA_CACHE" {
            let p = ("~/Library/Group Containers/6N38VWS5BX.ru.keepcoder.Telegram/appstore" as NSString).expandingTildeInPath
            NSWorkspace.shared.selectFile(p, inFileViewerRootedAtPath: "")
            return
        }
        if path.hasPrefix("SIM_RUNTIME_") {
            let p = "/Library/Developer/CoreSimulator/Volumes"
            NSWorkspace.shared.selectFile(p, inFileViewerRootedAtPath: "")
            return
        }
        let expanded = (path as NSString).expandingTildeInPath
        NSWorkspace.shared.selectFile(expanded, inFileViewerRootedAtPath: "")
    }

    /// Calculates total Telegram media and animation cache size
    public func calculateTelegramCacheSize() -> Int64 {
        let appstoreDir = ("~/Library/Group Containers/6N38VWS5BX.ru.keepcoder.Telegram/appstore" as NSString).expandingTildeInPath
        let fm = FileManager.default
        guard fm.fileExists(atPath: appstoreDir) else { return 0 }
        
        var total: Int64 = 0
        guard let items = try? fm.contentsOfDirectory(atPath: appstoreDir) else { return 0 }
        
        for item in items {
            let itemPath = (appstoreDir as NSString).appendingPathComponent(item)
            if item.hasPrefix("account-") {
                let mediaPath = (itemPath as NSString).appendingPathComponent("postbox/media")
                if fm.fileExists(atPath: mediaPath) {
                    total += calculateSize(at: mediaPath)
                }
            } else if item == "trlottie-animations" || item == "temp" || item == "logs" {
                total += calculateSize(at: itemPath)
            }
        }
        return total
    }

    /// Safely clears Telegram media caches without touching credentials or message databases
    public func clearTelegramMediaCache() throws {
        let appstoreDir = ("~/Library/Group Containers/6N38VWS5BX.ru.keepcoder.Telegram/appstore" as NSString).expandingTildeInPath
        let fm = FileManager.default
        guard fm.fileExists(atPath: appstoreDir) else { return }
        
        guard let items = try? fm.contentsOfDirectory(atPath: appstoreDir) else { return }
        for item in items {
            let itemPath = (appstoreDir as NSString).appendingPathComponent(item)
            if item.hasPrefix("account-") {
                let mediaPath = (itemPath as NSString).appendingPathComponent("postbox/media")
                if fm.fileExists(atPath: mediaPath) {
                    try? clearDirectoryContents(at: mediaPath)
                }
            } else if item == "trlottie-animations" || item == "temp" || item == "logs" {
                try? clearDirectoryContents(at: itemPath)
            }
        }
    }

    public struct SimRuntimeInfo: Sendable {
        public let id: String
        public let name: String
        public let version: String
        public let build: String
        public let sizeBytes: Int64
        public let isDeletable: Bool

        public init(id: String, name: String, version: String, build: String, sizeBytes: Int64, isDeletable: Bool) {
            self.id = id
            self.name = name
            self.version = version
            self.build = build
            self.sizeBytes = sizeBytes
            self.isDeletable = isDeletable
        }
    }

    /// Discovers installed Xcode Simulator Runtimes via simctl
    public func listSimctlRuntimes() -> [SimRuntimeInfo] {
        let res = runCommand("/usr/bin/xcrun", arguments: ["simctl", "runtime", "list", "-j"])
        guard res.code == 0, let data = res.output.data(using: .utf8) else { return [] }
        
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: [String: Any]] else {
            return []
        }
        
        var runtimes: [SimRuntimeInfo] = []
        for (uuid, info) in json {
            let version = (info["version"] as? String) ?? ""
            let build = (info["build"] as? String) ?? ""
            let size = (info["sizeBytes"] as? Int64) ?? 0
            let deletable = (info["deletable"] as? Bool) ?? true
            let name = "iOS \(version) (\(build)) Simulator Runtime"
            
            runtimes.append(SimRuntimeInfo(
                id: uuid,
                name: name,
                version: version,
                build: build,
                sizeBytes: size,
                isDeletable: deletable
            ))
        }
        return runtimes.sorted { $0.sizeBytes > $1.sizeBytes }
    }

    /// Deletes the contents of a directory while preserving the parent directory
    public func clearDirectoryContents(at path: String) throws {
        let expanded = (path as NSString).expandingTildeInPath
        let fm = FileManager.default
        guard fm.fileExists(atPath: expanded) else { return }

        let contents = try fm.contentsOfDirectory(atPath: expanded)
        for item in contents {
            let itemPath = (expanded as NSString).appendingPathComponent(item)
            try fm.removeItem(atPath: itemPath)
        }
    }

    /// Deletes an item or path directly
    public func removeItem(at path: String) throws {
        let expanded = (path as NSString).expandingTildeInPath
        let fm = FileManager.default
        if fm.fileExists(atPath: expanded) {
            try fm.removeItem(atPath: expanded)
        }
    }

    /// Runs a process synchronously with arguments and returns exit code & output
    @discardableResult
    public func runCommand(_ executable: String, arguments: [String]) -> (code: Int32, output: String) {
        let process = Process()
        let pipe = Pipe()
        
        process.executableURL = URL(fileURLWithPath: executable)
        process.arguments = arguments
        process.standardOutput = pipe
        process.standardError = pipe
        
        do {
            try process.run()
            process.waitUntilExit()
            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            let output = String(data: data, encoding: .utf8) ?? ""
            return (process.terminationStatus, output)
        } catch {
            return (-1, error.localizedDescription)
        }
    }

    /// Discovers Flutter and Dart build artifacts (build/ and .dart_tool/) in candidate roots
    public func findFlutterBuildArtifacts(in searchRoots: [String], minSizeMB: Int64 = 20) -> [CleanItem] {
        var results: [CleanItem] = []
        let fm = FileManager.default

        for root in searchRoots {
            let expandedRoot = (root as NSString).expandingTildeInPath
            guard fm.fileExists(atPath: expandedRoot) else { continue }
            
            let rootURL = URL(fileURLWithPath: expandedRoot)
            guard let enumerator = fm.enumerator(
                at: rootURL,
                includingPropertiesForKeys: [.isDirectoryKey],
                options: [.skipsPackageDescendants],
                errorHandler: nil
            ) else { continue }

            while let fileURL = enumerator.nextObject() as? URL {
                let components = fileURL.pathComponents
                let rootComponents = rootURL.pathComponents
                if components.count - rootComponents.count > 4 {
                    enumerator.skipDescendants()
                    continue
                }

                if fileURL.path.contains("/node_modules/") {
                    enumerator.skipDescendants()
                    continue
                }

                let last = fileURL.lastPathComponent
                if last == "build" || last == ".dart_tool" {
                    enumerator.skipDescendants()
                    
                    let sizeBytes = calculateSize(at: fileURL.path)
                    let sizeMB = sizeBytes / (1024 * 1024)
                    
                    if sizeMB >= minSizeMB {
                        let projectName = fileURL.deletingLastPathComponent().lastPathComponent
                        let itemName = "\(projectName)/\(last)"
                        let note = last == "build" 
                            ? "Cold compile on next build." 
                            : "Regenerates upon 'flutter pub get'."
                        
                        results.append(CleanItem(
                            name: itemName,
                            path: fileURL.path,
                            category: "Flutter Projects",
                            tier: .free,
                            sizeBytes: sizeBytes,
                            isSelected: true,
                            isDeletable: true,
                            explanation: "Build output or tool cache for \(projectName).",
                            rebuildNote: note,
                            iconName: "hammer.fill"
                        ))
                    }
                }
            }
        }

        return results
    }

    /// Scans `/Applications` and `~/Applications` for application bundles and calculates their size
    public func scanApplications() -> [AppItem] {
        let candidateDirs = ["/Applications", ("~/Applications" as NSString).expandingTildeInPath]
        var apps: [AppItem] = []
        let fm = FileManager.default

        for dir in candidateDirs {
            guard let contents = try? fm.contentsOfDirectory(atPath: dir) else { continue }
            for item in contents where item.hasSuffix(".app") {
                let appPath = (dir as NSString).appendingPathComponent(item)

                // Info.plist metadata
                var appName = (item as NSString).deletingPathExtension
                var bundleID = ""
                var version = ""
                
                let infoPlistPath = (appPath as NSString).appendingPathComponent("Contents/Info.plist")
                if let plistData = NSDictionary(contentsOfFile: infoPlistPath) {
                    if let displayName = plistData["CFBundleDisplayName"] as? String, !displayName.isEmpty {
                        appName = displayName
                    } else if let cfName = plistData["CFBundleName"] as? String, !cfName.isEmpty {
                        appName = cfName
                    }
                    bundleID = (plistData["CFBundleIdentifier"] as? String) ?? ""
                    version = (plistData["CFBundleShortVersionString"] as? String) ?? ""
                }

                let size = calculateSize(at: appPath)
                let attrs = try? fm.attributesOfItem(atPath: appPath)
                let modDate = attrs?[.modificationDate] as? Date

                let isSystem = appPath.hasPrefix("/System/") || appPath.hasPrefix("/System/Applications")

                apps.append(AppItem(
                    name: appName,
                    bundleIdentifier: bundleID,
                    version: version,
                    path: appPath,
                    sizeBytes: size,
                    lastModified: modDate,
                    isSystemApp: isSystem,
                    isSelected: false
                ))
            }
        }

        return apps.sorted { $0.sizeBytes > $1.sizeBytes }
    }

    /// Scans for large folders and standalone large files in target paths
    public func scanLargeFoldersAndFiles(
        minFolderSizeBytes: Int64 = 400 * 1024 * 1024, // 400 MB
        minFileSizeBytes: Int64 = 80 * 1024 * 1024      // 80 MB
    ) -> [LargeStorageItem] {
        let fm = FileManager.default
        let home = NSHomeDirectory()
        
        var items: [LargeStorageItem] = []

        // 1. Scan immediate subdirectories in home and library for big folders
        let folderScanTargets = [
            home,
            (home as NSString).appendingPathComponent("Library"),
            (home as NSString).appendingPathComponent("Downloads"),
            (home as NSString).appendingPathComponent("Documents"),
            (home as NSString).appendingPathComponent("Desktop"),
            (home as NSString).appendingPathComponent("development"),
            (home as NSString).appendingPathComponent("development/Projects")
        ]

        var scannedPaths = Set<String>()

        for target in folderScanTargets {
            guard let contents = try? fm.contentsOfDirectory(atPath: target) else { continue }
            for sub in contents {
                if sub.hasPrefix(".") && sub != ".gradle" && sub != ".cache" && sub != ".pub-cache" {
                    continue
                }
                let fullPath = (target as NSString).appendingPathComponent(sub)
                guard !scannedPaths.contains(fullPath) else { continue }
                scannedPaths.insert(fullPath)

                var isDir: ObjCBool = false
                guard fm.fileExists(atPath: fullPath, isDirectory: &isDir) else { continue }

                if isDir.boolValue {
                    // Do not treat .app or .framework as folders here
                    if sub.hasSuffix(".app") || sub.hasSuffix(".framework") { continue }

                    let size = calculateSize(at: fullPath)
                    if size >= minFolderSizeBytes {
                        let attrs = try? fm.attributesOfItem(atPath: fullPath)
                        let modDate = attrs?[.modificationDate] as? Date

                        items.append(LargeStorageItem(
                            name: sub,
                            path: fullPath,
                            isDirectory: true,
                            sizeBytes: size,
                            kindDescription: "Folder",
                            lastModified: modDate,
                            isSelected: false
                        ))
                    }
                } else {
                    // Top-level file check
                    let attrs = try? fm.attributesOfItem(atPath: fullPath)
                    let size = (attrs?[.size] as? Int64) ?? 0
                    if size >= minFileSizeBytes {
                        let modDate = attrs?[.modificationDate] as? Date
                        let ext = (sub as NSString).pathExtension.uppercased()
                        let kind = ext.isEmpty ? "File" : "\(ext) File"

                        items.append(LargeStorageItem(
                            name: sub,
                            path: fullPath,
                            isDirectory: false,
                            sizeBytes: size,
                            kindDescription: kind,
                            lastModified: modDate,
                            isSelected: false
                        ))
                    }
                }
            }
        }

        // 2. Scan deeper into Downloads and Desktop for large files (> 80 MB)
        let deepFileScanDirs = [
            (home as NSString).appendingPathComponent("Downloads"),
            (home as NSString).appendingPathComponent("Desktop"),
            (home as NSString).appendingPathComponent("Documents")
        ]

        for dir in deepFileScanDirs {
            let dirURL = URL(fileURLWithPath: dir)
            guard let enumerator = fm.enumerator(
                at: dirURL,
                includingPropertiesForKeys: [.fileSizeKey, .isRegularFileKey, .contentModificationDateKey],
                options: [.skipsPackageDescendants],
                errorHandler: nil
            ) else { continue }

            while let fileURL = enumerator.nextObject() as? URL {
                guard let values = try? fileURL.resourceValues(forKeys: [.fileSizeKey, .isRegularFileKey, .contentModificationDateKey]),
                      values.isRegularFile == true else {
                    continue
                }

                let size = Int64(values.fileSize ?? 0)
                if size >= minFileSizeBytes && !scannedPaths.contains(fileURL.path) {
                    scannedPaths.insert(fileURL.path)
                    let ext = fileURL.pathExtension.uppercased()
                    let kind = ext.isEmpty ? "Large File" : "\(ext) File"

                    items.append(LargeStorageItem(
                        name: fileURL.lastPathComponent,
                        path: fileURL.path,
                        isDirectory: false,
                        sizeBytes: size,
                        kindDescription: kind,
                        lastModified: values.contentModificationDate,
                        isSelected: false
                    ))
                }
            }
        }

        return items.sorted { $0.sizeBytes > $1.sizeBytes }
    }
}
