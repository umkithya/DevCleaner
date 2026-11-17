import Foundation
import SwiftUI
import Combine

@MainActor
public final class CleanerEngine: ObservableObject {
    // Navigation Tab
    @Published public var activeTab: AppTab = .devCaches

    // Disk Metrics
    @Published public var volumeInfo: DiskVolumeInfo = DiskVolumeInfo()

    // --- Tab 1: Dev Caches ---
    @Published public var items: [CleanItem] = []
    @Published public var isScanning: Bool = false
    @Published public var isCleaning: Bool = false
    @Published public var scanProgress: Double = 0.0
    @Published public var currentStatus: String = "Ready to scan"
    @Published public var selectedFilter: String = "All"
    @Published public var projectSearchPaths: [String] = ["~/development", "~/Projects", "~/Documents"]
    @Published public var lastReclaimedBytes: Int64 = 0
    @Published public var showCleanConfirmation: Bool = false
    @Published public var showSuccessSheet: Bool = false

    // --- Tab 2: Applications ---
    @Published public var appItems: [AppItem] = []
    @Published public var isScanningApps: Bool = false
    @Published public var appSearchQuery: String = ""
    @Published public var showAppDeleteConfirmation: Bool = false

    // --- Tab 3: Large Folders & Files ---
    @Published public var largeStorageItems: [LargeStorageItem] = []
    @Published public var isScanningLargeStorage: Bool = false
    @Published public var storageCategoryFilter: String = "All"
    @Published public var minSizeThresholdMB: Int64 = 300
    @Published public var showStorageDeleteConfirmation: Bool = false

    private let diskManager = DiskManager.shared

    public init() {
        refreshVolumeInfo()
    }

    public func refreshVolumeInfo() {
        self.volumeInfo = diskManager.fetchVolumeInfo()
    }

    // MARK: - Tab 1 Helpers (Dev Caches)

    public var totalSelectedBytes: Int64 {
        items.filter { $0.isSelected && $0.isDeletable }.reduce(0) { $0 + $1.sizeBytes }
    }

    public var totalReclaimableBytes: Int64 {
        items.filter { $0.isDeletable }.reduce(0) { $0 + $1.sizeBytes }
    }

    public var formattedSelectedSize: String {
        ByteCountFormatter.string(fromByteCount: totalSelectedBytes, countStyle: .file)
    }

    public var formattedReclaimableSize: String {
        ByteCountFormatter.string(fromByteCount: totalReclaimableBytes, countStyle: .file)
    }

    public var filteredItems: [CleanItem] {
        switch selectedFilter {
        case "Safe (Free & Cheap)":
            return items.filter { $0.tier == .free || $0.tier == .cheap }
        case "Free Tier":
            return items.filter { $0.tier == .free }
        case "Cheap Tier":
            return items.filter { $0.tier == .cheap }
        case "Real Loss":
            return items.filter { $0.tier == .realLoss }
        case "Protected":
            return items.filter { $0.tier == .protected }
        default:
            return items
        }
    }

    public func selectAllSafe() {
        for i in items.indices {
            if items[i].tier == .free || items[i].tier == .cheap {
                items[i].isSelected = true
            } else {
                items[i].isSelected = false
            }
        }
    }

    public func selectAll() {
        for i in items.indices {
            if items[i].isDeletable {
                items[i].isSelected = true
            }
        }
    }

    public func deselectAll() {
        for i in items.indices {
            items[i].isSelected = false
        }
    }

    public func toggleItem(_ itemID: UUID) {
        if let idx = items.firstIndex(where: { $0.id == itemID }) {
            if items[idx].isDeletable {
                items[idx].isSelected.toggle()
            }
        }
    }

    public func scan() async {
        isScanning = true
        scanProgress = 0.0
        currentStatus = "Reading volume data..."
        refreshVolumeInfo()

        var discovered: [CleanItem] = []
        let manager = self.diskManager

        let standardCandidates: [(name: String, path: String, category: String, tier: CleanTier, icon: String, note: String, rebuild: String)] = [
            // Free Tier (Safe to delete, rebuilds automatically)
            ("Xcode DerivedData", "~/Library/Developer/Xcode/DerivedData", "Xcode", .free, "hammer.fill", "Cached intermediate build objects and indexes.", "Rebuilds silently on compilation."),
            ("Python UV Cache", "~/.cache/uv", "Package Managers", .free, "terminal.fill", "Cached Python packages and wheels from uv.", "Silently rebuilds upon uv pip/run."),
            ("NPM Package Cache", "~/.npm", "Package Managers", .free, "circle.hexagongrid.fill", "Downloaded packages and tarballs from npm registry.", "Silently re-downloads on npm install."),
            ("Dart Analysis Server Cache", "~/.dartServer", "Flutter / Dart", .free, "handyman.fill", "AST indexes and symbol resolution caches for Dart & Flutter.", "Silently re-indexes on project open."),
            ("Gradle Caches", "~/.gradle/caches", "Android / Gradle", .free, "shippingbox.fill", "Downloaded artifacts, jars, and transform caches.", "Re-downloads dependencies automatically."),
            ("CocoaPods Cache", "~/Library/Caches/CocoaPods", "Package Managers", .free, "archivebox.fill", "Downloaded zip archives of CocoaPods specs.", "Re-downloads upon 'pod install'."),
            ("Homebrew Cache", "~/Library/Caches/Homebrew", "Package Managers", .free, "mug.fill", "Downloaded bottle tarballs for installed formulas.", "Re-downloads if bottles needed again."),
            ("Pip Cache", "~/Library/Caches/pip", "Package Managers", .free, "terminal.fill", "Cached Python wheel packages.", "Silently rebuilds upon 'pip install'."),
            ("Node-Gyp Cache", "~/Library/Caches/node-gyp", "Package Managers", .free, "circle.hexagongrid.fill", "Native C++ headers for NodeJS native addons.", "Re-downloads when rebuilding native node packages."),
            ("NuGet Package Cache", "~/.nuget/packages", "Package Managers", .free, "shippingbox.fill", "Downloaded NuGet packages for .NET/C# projects.", "Re-downloads upon dotnet restore."),
            ("Yarn Package Cache", "~/Library/Caches/Yarn", "Package Managers", .free, "shippingbox.fill", "Cached yarn package archives.", "Re-downloads on yarn install."),
            ("SwiftPM Cache", "~/Library/Caches/org.swift.swiftpm", "Xcode", .free, "swift", "Cloned git repositories and artifact caches for SwiftPM.", "Re-downloads upon swift package resolve."),
            ("Android Tools Cache", "~/.android/cache", "Android / Gradle", .free, "terminal.fill", "Temporary Android SDK and tools cache.", "Silently recreates on emulator launch."),

            // Cheap Tier (Rebuilds upon next use, minor slowdown or re-download)
            ("VS Code Workspace Storage", "~/Library/Application Support/Code/User/workspaceStorage", "App Caches", .cheap, "app.badge.fill", "Cached workspace states, editor indexes, and search cache.", "Silently re-indexes on workspace open."),
            ("Claude Desktop Cache", "~/Library/Application Support/Claude/Cache", "App Caches", .cheap, "bubble.left.and.bubble.right.fill", "Cached conversation assets and desktop app cache.", "Re-downloads on app open."),
            ("Chrome Browser Cache", "~/Library/Caches/Google/Chrome", "App Caches", .cheap, "network", "Cached web pages, images, and script assets.", "Re-downloads during browsing."),
            ("iOS DeviceSupport", "~/Library/Developer/Xcode/iOS DeviceSupport", "Xcode", .cheap, "iphone", "Symbolicated OS files from physical test devices.", "Slow first reconnect per physical device."),
            ("watchOS DeviceSupport", "~/Library/Developer/Xcode/watchOS DeviceSupport", "Xcode", .cheap, "applewatch", "Symbolicated watchOS system binaries.", "Slow first reconnect per watch."),
            ("iOS Device Logs", "~/Library/Developer/Xcode/iOS Device Logs", "Xcode", .cheap, "doc.text.fill", "Crash logs collected from physical iOS test devices.", "Crash history is cleared."),
            ("VS Code Update Cache", "~/Library/Caches/com.microsoft.VSCode.ShipIt", "App Caches", .cheap, "app.badge.fill", "Leftover update package installers.", "None."),
            ("Postman Update Cache", "~/Library/Caches/com.postmanlabs.mac.ShipIt", "App Caches", .cheap, "network", "Leftover update package installers.", "None."),
            ("Playwright Browsers Cache", "~/Library/Caches/ms-playwright", "App Caches", .cheap, "play.desktopcomputer", "Downloaded headless browsers for web testing.", "Re-installs on npx playwright install."),
            ("System & User Logs", "~/Library/Logs", "System", .cheap, "newspaper.fill", "Historical diagnostic logging and crash reports.", "Fresh logs are created automatically."),

            // Real Loss Tier (Explicit user consent required)
            ("CoreSimulator Devices State", "~/Library/Developer/CoreSimulator/Devices", "Simulators", .realLoss, "ipad.and.iphone", "Data, apps, and sandboxes inside iOS Simulator instances.", "App data inside simulators will be erased."),
            ("Android Emulator System Images", "~/Library/Android/sdk/system-images", "Android / Gradle", .realLoss, "laptopcomputer.and.iphone", "Operating system images for Android emulators.", "Re-download via Android Studio SDK Manager."),
            ("Android Virtual Devices (AVD)", "~/.android/avd", "Android / Gradle", .realLoss, "iphone", "Created Android virtual device instances and disk state.", "Recreate in Android Studio Device Manager."),
            ("Ollama Local AI Models", "~/.ollama/models", "AI Models", .realLoss, "brain.head.profile", "Locally downloaded LLM model weights (e.g. Llama, Mistral).", "Re-pull via 'ollama pull <model>'."),
            ("Hugging Face Hub Cache", "~/.cache/huggingface/hub", "AI Models", .realLoss, "brain.head.profile", "Downloaded machine learning models and datasets.", "Re-downloads upon script run."),
            ("Docker Desktop VM Disk", "~/Library/Containers/com.docker.docker/Data/vms", "Docker", .realLoss, "shippingbox.fill", "Virtual disk holding container images and volumes.", "Run 'docker system prune -a --volumes' or restart Docker."),

            // Protected Tier (Irreplaceable - NEVER deleted)
            ("Dart Pub Cache", "~/.pub-cache", "Protected", .protected, "lock.shield.fill", "Dart & Flutter pub packages. Breaking offline builds.", "Protected: NEVER deleted."),
            ("Xcode Archives", "~/Library/Developer/Xcode/Archives", "Protected", .protected, "lock.shield.fill", "Source of dSYMs for published App Store releases.", "Protected: NEVER deleted."),
            ("iOS MobileSync Backups", "~/Library/Application Support/MobileSync/Backup", "Protected", .protected, "lock.shield.fill", "Personal iPhone & iPad backup archives.", "Protected: NEVER deleted."),
            ("Flutter SDK", "~/flutter", "Protected", .protected, "lock.shield.fill", "Core Flutter framework toolchain.", "Protected: NEVER deleted."),
            ("FVM Versions", "~/fvm", "Protected", .protected, "lock.shield.fill", "Cached Flutter Version Manager toolchains.", "Protected: NEVER deleted.")
        ]

        let totalSteps = Double(standardCandidates.count + 4)
        var step = 0.0

        for candidate in standardCandidates {
            step += 1.0
            scanProgress = step / totalSteps
            currentStatus = "Scanning \(candidate.name)..."

            let targetPath = candidate.path
            let size = await Task.detached(priority: .userInitiated) {
                manager.calculateSize(at: targetPath)
            }.value

            if size > 0 || candidate.tier == .protected {
                let isSelectable = candidate.tier != .protected
                let shouldSelect = candidate.tier == .free || candidate.tier == .cheap
                
                discovered.append(CleanItem(
                    name: candidate.name,
                    path: candidate.path,
                    category: candidate.category,
                    tier: candidate.tier,
                    sizeBytes: size,
                    isSelected: shouldSelect && isSelectable,
                    isDeletable: isSelectable,
                    explanation: candidate.note,
                    rebuildNote: candidate.rebuild,
                    iconName: candidate.icon
                ))
            }
        }

        step += 1.0
        scanProgress = step / totalSteps
        currentStatus = "Discovering project build folders..."
        let searchPaths = self.projectSearchPaths
        let flutterArtifacts = await Task.detached(priority: .userInitiated) {
            manager.findFlutterBuildArtifacts(in: searchPaths, minSizeMB: 10)
        }.value
        discovered.append(contentsOf: flutterArtifacts)

        step += 1.0
        scanProgress = step / totalSteps
        currentStatus = "Scanning Telegram media cache..."
        let telegramSize = await Task.detached(priority: .userInitiated) {
            manager.calculateTelegramCacheSize()
        }.value
        if telegramSize > 0 {
            discovered.append(CleanItem(
                name: "Telegram Media Cache",
                path: "TELEGRAM_MEDIA_CACHE",
                category: "App Caches",
                tier: .cheap,
                sizeBytes: telegramSize,
                isSelected: true,
                isDeletable: true,
                explanation: "Cached photos, videos, and stickers. Preserves all accounts & messages.",
                rebuildNote: "Re-downloads automatically on demand from Telegram cloud.",
                iconName: "paperplane.fill"
            ))
        }

        step += 1.0
        scanProgress = step / totalSteps
        currentStatus = "Scanning Xcode simulator runtimes..."
        let simRuntimes = await Task.detached(priority: .userInitiated) {
            manager.listSimctlRuntimes()
        }.value
        for rt in simRuntimes {
            discovered.append(CleanItem(
                name: rt.name,
                path: "SIM_RUNTIME_\(rt.id)",
                category: "Simulators",
                tier: .realLoss,
                sizeBytes: rt.sizeBytes,
                isSelected: false,
                isDeletable: rt.isDeletable,
                explanation: "Complete simulator OS disk image (\(rt.version), build \(rt.build)).",
                rebuildNote: "Re-download via Xcode Settings > Platforms.",
                iconName: "ipad.and.iphone",
                isSimctlAction: true,
                simctlCommand: "runtime delete \(rt.id)"
            ))
        }

        step += 1.0
        scanProgress = step / totalSteps
        currentStatus = "Checking simulator health..."
        let simctlResult = await Task.detached(priority: .utility) {
            manager.runCommand("/usr/bin/xcrun", arguments: ["simctl", "list", "devices", "unavailable"])
        }.value
        if simctlResult.output.contains("Unavailable") {
            discovered.append(CleanItem(
                name: "Unavailable Simulator Devices",
                path: "xcrun simctl delete unavailable",
                category: "Simulators",
                tier: .realLoss,
                sizeBytes: 0,
                isSelected: false,
                isDeletable: true,
                explanation: "Orphaned simulator instances from older Xcode versions.",
                rebuildNote: "Removes dead simulator metadata.",
                iconName: "xmark.bin.fill",
                isSimctlAction: true,
                simctlCommand: "delete unavailable"
            ))
        }

        self.items = discovered.sorted { $0.sizeBytes > $1.sizeBytes }
        self.scanProgress = 1.0
        self.isScanning = false
        self.currentStatus = "Scan complete. Found \(self.items.count) items."
        self.refreshVolumeInfo()
    }

    public func cleanSelected() async {
        let selected = items.filter { $0.isSelected && $0.isDeletable }
        guard !selected.isEmpty else { return }

        isCleaning = true
        currentStatus = "Starting cleanup..."
        let freeBefore = volumeInfo.freeBytes

        let sorted = selected.sorted { $0.sizeBytes > $1.sizeBytes }
        let totalCount = Double(sorted.count)
        var completed = 0.0
        let manager = self.diskManager

        for item in sorted {
            completed += 1.0
            scanProgress = completed / totalCount
            currentStatus = "Cleaning \(item.name)..."

            let isSimctl = item.isSimctlAction
            let cmd = item.simctlCommand
            let itemName = item.name
            let targetPath = item.path

            if isSimctl, let cmd = cmd {
                _ = await Task.detached(priority: .userInitiated) {
                    if cmd == "delete unavailable" {
                        manager.runCommand("/usr/bin/xcrun", arguments: ["simctl", "delete", "unavailable"])
                    } else if cmd.hasPrefix("runtime delete ") {
                        let uuid = String(cmd.dropFirst("runtime delete ".count))
                        manager.runCommand("/usr/bin/xcrun", arguments: ["simctl", "runtime", "delete", uuid])
                    }
                }.value
            } else if targetPath == "TELEGRAM_MEDIA_CACHE" || itemName == "Telegram Media Cache" {
                _ = await Task.detached(priority: .userInitiated) {
                    try? manager.clearTelegramMediaCache()
                }.value
            } else if itemName == "CoreSimulator Devices State" {
                _ = await Task.detached(priority: .userInitiated) {
                    manager.runCommand("/usr/bin/xcrun", arguments: ["simctl", "shutdown", "all"])
                    manager.runCommand("/usr/bin/xcrun", arguments: ["simctl", "erase", "all"])
                }.value
            } else if targetPath.contains("com.docker.docker/Data/vms") {
                _ = await Task.detached(priority: .userInitiated) {
                    // Try docker CLI prune if docker command exists
                    _ = manager.runCommand("/usr/local/bin/docker", arguments: ["system", "prune", "-a", "--volumes", "-f"])
                    // Clear the VM disk container
                    try? manager.clearDirectoryContents(at: targetPath)
                }.value
            } else {
                _ = await Task.detached(priority: .userInitiated) {
                    let expanded = (targetPath as NSString).expandingTildeInPath
                    var isDir: ObjCBool = false
                    if FileManager.default.fileExists(atPath: expanded, isDirectory: &isDir) {
                        if isDir.boolValue {
                            try? manager.clearDirectoryContents(at: targetPath)
                        } else {
                            try? manager.removeItem(at: targetPath)
                        }
                    }
                }.value
            }
        }

        refreshVolumeInfo()
        let freeAfter = volumeInfo.freeBytes
        lastReclaimedBytes = max(0, freeAfter - freeBefore)

        isCleaning = false
        currentStatus = "Cleanup finished! Reclaimed \(ByteCountFormatter.string(fromByteCount: lastReclaimedBytes, countStyle: .file))."
        showSuccessSheet = true

        await scan()
    }

    // MARK: - Tab 2: Applications Scan & Actions

    public var filteredAppItems: [AppItem] {
        if appSearchQuery.trimmingCharacters(in: .whitespaces).isEmpty {
            return appItems
        }
        let query = appSearchQuery.lowercased()
        return appItems.filter {
            $0.name.lowercased().contains(query) ||
            $0.bundleIdentifier.lowercased().contains(query)
        }
    }

    public var selectedAppsTotalBytes: Int64 {
        appItems.filter { $0.isSelected }.reduce(0) { $0 + $1.sizeBytes }
    }

    public var formattedSelectedAppsSize: String {
        ByteCountFormatter.string(fromByteCount: selectedAppsTotalBytes, countStyle: .file)
    }

    public func toggleAppSelection(_ id: UUID) {
        if let idx = appItems.firstIndex(where: { $0.id == id }) {
            if !appItems[idx].isSystemApp {
                appItems[idx].isSelected.toggle()
            }
        }
    }

    public func scanApps() async {
        isScanningApps = true
        currentStatus = "Scanning installed applications..."
        let manager = self.diskManager
        
        let apps = await Task.detached(priority: .userInitiated) {
            manager.scanApplications()
        }.value

        self.appItems = apps
        self.isScanningApps = false
        self.currentStatus = "Found \(apps.count) applications."
        self.refreshVolumeInfo()
    }

    public func deleteSelectedApps() async {
        let toDelete = appItems.filter { $0.isSelected && !$0.isSystemApp }
        guard !toDelete.isEmpty else { return }

        let manager = self.diskManager
        for app in toDelete {
            _ = await Task.detached(priority: .userInitiated) {
                try? manager.moveToTrash(at: app.path)
            }.value
        }

        await scanApps()
    }

    // MARK: - Tab 3: Large Folders & Files Scan & Actions

    public var filteredLargeStorageItems: [LargeStorageItem] {
        switch storageCategoryFilter {
        case "Folders Only":
            return largeStorageItems.filter { $0.isDirectory }
        case "Files Only":
            return largeStorageItems.filter { !$0.isDirectory }
        default:
            return largeStorageItems
        }
    }

    public var selectedLargeStorageTotalBytes: Int64 {
        largeStorageItems.filter { $0.isSelected }.reduce(0) { $0 + $1.sizeBytes }
    }

    public var formattedSelectedStorageSize: String {
        ByteCountFormatter.string(fromByteCount: selectedLargeStorageTotalBytes, countStyle: .file)
    }

    public func toggleStorageItemSelection(_ id: UUID) {
        if let idx = largeStorageItems.firstIndex(where: { $0.id == id }) {
            largeStorageItems[idx].isSelected.toggle()
        }
    }

    public func scanLargeStorage() async {
        isScanningLargeStorage = true
        currentStatus = "Searching for big folders and large files..."
        let threshold = minSizeThresholdMB * 1024 * 1024
        let manager = self.diskManager

        let found = await Task.detached(priority: .userInitiated) {
            manager.scanLargeFoldersAndFiles(minFolderSizeBytes: threshold, minFileSizeBytes: 80 * 1024 * 1024)
        }.value

        self.largeStorageItems = found
        self.isScanningLargeStorage = false
        self.currentStatus = "Found \(found.count) large items (> \(minSizeThresholdMB) MB)."
        self.refreshVolumeInfo()
    }

    public func deleteSelectedStorageItems() async {
        let toDelete = largeStorageItems.filter { $0.isSelected }
        guard !toDelete.isEmpty else { return }

        let manager = self.diskManager
        for item in toDelete {
            _ = await Task.detached(priority: .userInitiated) {
                try? manager.moveToTrash(at: item.path)
            }.value
        }

        await scanLargeStorage()
    }

    // Helper: Reveal any path in Finder
    public func revealInFinder(path: String) {
        diskManager.revealInFinder(at: path)
    }
}
