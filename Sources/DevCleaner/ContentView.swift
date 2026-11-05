import SwiftUI
import AppKit

public struct ContentView: View {
    @StateObject private var engine = CleanerEngine()
    @State private var showingInfoForItem: CleanItem? = nil

    public init() {}

    public var body: some View {
        VStack(spacing: 0) {
            // Header: Disk Space & System Volume
            HeaderVolumeView(engine: engine)
                .padding()
                .background(Color(NSColor.windowBackgroundColor))
            
            Divider()

            // Main Tab Navigation Bar
            MainNavigationTabBar(engine: engine)
                .padding(.horizontal)
                .padding(.vertical, 8)
                .background(Color(NSColor.controlBackgroundColor))

            Divider()

            // Tab Content
            switch engine.activeTab {
            case .devCaches:
                DevCachesTabView(engine: engine, showingInfoForItem: $showingInfoForItem)
            case .applications:
                ApplicationsTabView(engine: engine)
            case .largeStorage:
                LargeStorageTabView(engine: engine)
            }
        }
        .frame(minWidth: 920, minHeight: 640)
        .task {
            await engine.scan()
        }
        .sheet(item: $showingInfoForItem) { item in
            ItemDetailSheet(item: item)
        }
        .sheet(isPresented: $engine.showCleanConfirmation) {
            CleanConfirmationSheet(engine: engine)
        }
        .sheet(isPresented: $engine.showSuccessSheet) {
            SuccessSheet(engine: engine)
        }
        .sheet(isPresented: $engine.showAppDeleteConfirmation) {
            AppDeleteConfirmationSheet(engine: engine)
        }
        .sheet(isPresented: $engine.showStorageDeleteConfirmation) {
            StorageDeleteConfirmationSheet(engine: engine)
        }
    }
}

// MARK: - Main Navigation Tab Bar
struct MainNavigationTabBar: View {
    @ObservedObject var engine: CleanerEngine

    var body: some View {
        HStack(spacing: 12) {
            ForEach(AppTab.allCases) { tab in
                Button(action: {
                    engine.activeTab = tab
                }) {
                    HStack(spacing: 8) {
                        Image(systemName: tab.iconName)
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(engine.activeTab == tab ? .white : .primary)

                        Text(tab.rawValue)
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(engine.activeTab == tab ? .white : .primary)

                        if badgeCount(for: tab) > 0 {
                            Text("\(badgeCount(for: tab))")
                                .font(.system(size: 11, weight: .bold))
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(engine.activeTab == tab ? Color.white.opacity(0.25) : Color(NSColor.separatorColor).opacity(0.35))
                                .foregroundStyle(engine.activeTab == tab ? .white : .secondary)
                                .clipShape(Capsule())
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                    .background(engine.activeTab == tab ? Color.accentColor : Color(NSColor.controlBackgroundColor))
                    .clipShape(RoundedRectangle(cornerRadius: 8))
                    .overlay(
                        RoundedRectangle(cornerRadius: 8)
                            .stroke(engine.activeTab == tab ? Color.clear : Color(NSColor.separatorColor).opacity(0.3), lineWidth: 1)
                    )
                }
                .buttonStyle(.plain)
            }

            Spacer()

            if engine.activeTab == .applications && !engine.isScanningApps {
                Button(action: {
                    Task { await engine.scanApps() }
                }) {
                    Label("Rescan Apps", systemImage: "arrow.clockwise")
                }
            } else if engine.activeTab == .largeStorage && !engine.isScanningLargeStorage {
                Button(action: {
                    Task { await engine.scanLargeStorage() }
                }) {
                    Label("Rescan Large Items", systemImage: "arrow.clockwise")
                }
            }
        }
    }

    private func badgeCount(for tab: AppTab) -> Int {
        switch tab {
        case .devCaches: return engine.items.count
        case .applications: return engine.appItems.count
        case .largeStorage: return engine.largeStorageItems.count
        }
    }
}

// MARK: - Header Volume View
struct HeaderVolumeView: View {
    @ObservedObject var engine: CleanerEngine

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Image(systemName: "internaldrive.fill")
                    .font(.system(size: 24))
                    .foregroundStyle(.blue.gradient)
                
                VStack(alignment: .leading, spacing: 2) {
                    Text(engine.volumeInfo.volumeName)
                        .font(.headline)
                    Text("Mount: \(engine.volumeInfo.mountPoint) (Data Volume)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Spacer()

                HStack(spacing: 16) {
                    VStack(alignment: .trailing, spacing: 2) {
                        Text("Free Space")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Text(engine.volumeInfo.formattedFree)
                            .font(.title2)
                            .fontWeight(.bold)
                            .foregroundStyle(engine.volumeInfo.usagePercentage > 0.9 ? .red : .primary)
                    }

                    VStack(alignment: .trailing, spacing: 2) {
                        Text("Total Capacity")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Text(engine.volumeInfo.formattedTotal)
                            .font(.title3)
                            .fontWeight(.semibold)
                    }
                }
            }

            // Visual Progress Bar
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 6)
                        .fill(Color(NSColor.separatorColor).opacity(0.3))

                    RoundedRectangle(cornerRadius: 6)
                        .fill(gaugeColor.gradient)
                        .frame(width: max(0, geo.size.width * CGFloat(engine.volumeInfo.usagePercentage)))
                }
            }
            .frame(height: 12)

            HStack {
                Text("\(Int(engine.volumeInfo.usagePercentage * 100))% used")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                Spacer()
                Text("\(engine.formattedReclaimableSize) reclaimable dev cache found")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var gaugeColor: Color {
        let pct = engine.volumeInfo.usagePercentage
        if pct > 0.90 { return .red }
        if pct > 0.80 { return .orange }
        return .blue
    }
}

// MARK: - Tab 1: Dev Caches View
struct DevCachesTabView: View {
    @ObservedObject var engine: CleanerEngine
    @Binding var showingInfoForItem: CleanItem?
    let filters = ["All", "Safe (Free & Cheap)", "Free Tier", "Cheap Tier", "Real Loss", "Protected"]

    var body: some View {
        VStack(spacing: 0) {
            // Sub-filter bar
            HStack {
                Picker("Filter", selection: $engine.selectedFilter) {
                    ForEach(filters, id: \.self) { filter in
                        Text(filter).tag(filter)
                    }
                }
                .pickerStyle(.segmented)
                .frame(maxWidth: 480)

                Spacer()

                Button("Select Safe") {
                    engine.selectAllSafe()
                }
                .buttonStyle(.borderless)
                .foregroundStyle(.green)
                .help("Select Free and Cheap tiers (Safe to rebuild)")

                Button("Select All") {
                    engine.selectAll()
                }
                .buttonStyle(.borderless)

                Button("Deselect All") {
                    engine.deselectAll()
                }
                .buttonStyle(.borderless)
                .foregroundStyle(.secondary)
            }
            .padding(.horizontal)
            .padding(.vertical, 8)
            .background(Color(NSColor.controlBackgroundColor).opacity(0.6))

            Divider()

            // List
            ZStack {
                if engine.items.isEmpty && !engine.isScanning {
                    EmptyStateView(title: "Ready to Scan Dev Caches", subtitle: "Scans Xcode DerivedData, Gradle caches, DeviceSupport, and Flutter build folders.") {
                        Task { await engine.scan() }
                    }
                } else {
                    List {
                        ForEach(engine.filteredItems) { item in
                            ItemRowView(item: item, engine: engine) {
                                showingInfoForItem = item
                            }
                        }
                    }
                    .listStyle(.inset(alternatesRowBackgrounds: true))
                }

                if engine.isScanning {
                    ScanOverlayView(progress: engine.scanProgress, status: engine.currentStatus)
                }

                if engine.isCleaning {
                    CleanOverlayView(status: engine.currentStatus)
                }
            }

            Divider()

            // Footer
            HStack {
                HStack(spacing: 8) {
                    if engine.isScanning || engine.isCleaning {
                        ProgressView()
                            .scaleEffect(0.7)
                            .frame(width: 16, height: 16)
                    } else {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundStyle(.green)
                    }
                    Text(engine.currentStatus)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Spacer()

                Button(action: {
                    Task { await engine.scan() }
                }) {
                    Label("Rescan", systemImage: "arrow.clockwise")
                }
                .disabled(engine.isScanning || engine.isCleaning)

                Button(action: {
                    engine.showCleanConfirmation = true
                }) {
                    Label("Clean Selected (\(engine.formattedSelectedSize))", systemImage: "trash.fill")
                        .fontWeight(.semibold)
                }
                .buttonStyle(.borderedProminent)
                .tint(.red)
                .disabled(engine.totalSelectedBytes == 0 || engine.isScanning || engine.isCleaning)
            }
            .padding(.horizontal)
            .padding(.vertical, 10)
            .background(Color(NSColor.windowBackgroundColor))
        }
    }
}

// MARK: - Tab 2: Applications View
struct ApplicationsTabView: View {
    @ObservedObject var engine: CleanerEngine

    var body: some View {
        VStack(spacing: 0) {
            // Search and Controls
            HStack {
                HStack {
                    Image(systemName: "magnifyingglass")
                        .foregroundStyle(.secondary)
                    TextField("Search applications...", text: $engine.appSearchQuery)
                        .textFieldStyle(.plain)
                    if !engine.appSearchQuery.isEmpty {
                        Button(action: { engine.appSearchQuery = "" }) {
                            Image(systemName: "xmark.circle.fill")
                                .foregroundStyle(.secondary)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(6)
                .background(Color(NSColor.textBackgroundColor))
                .clipShape(RoundedRectangle(cornerRadius: 8))
                .frame(maxWidth: 320)

                Spacer()

                Text("\(engine.appItems.count) apps installed")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                Button(action: {
                    Task { await engine.scanApps() }
                }) {
                    Label("Scan Applications", systemImage: "arrow.clockwise")
                }
                .disabled(engine.isScanningApps)
            }
            .padding(.horizontal)
            .padding(.vertical, 8)
            .background(Color(NSColor.controlBackgroundColor).opacity(0.6))

            Divider()

            ZStack {
                if engine.appItems.isEmpty && !engine.isScanningApps {
                    EmptyStateView(title: "Find Big Applications", subtitle: "Scans /Applications and ~/Applications to find heavy apps taking up gigabytes.") {
                        Task { await engine.scanApps() }
                    }
                } else {
                    List {
                        ForEach(engine.filteredAppItems) { app in
                            AppRowView(app: app, engine: engine)
                        }
                    }
                    .listStyle(.inset(alternatesRowBackgrounds: true))
                }

                if engine.isScanningApps {
                    ScanOverlayView(progress: 0.5, status: "Scanning applications...")
                }
            }

            Divider()

            // Footer
            HStack {
                Text(engine.selectedAppsTotalBytes > 0 ? "Selected: \(engine.formattedSelectedAppsSize)" : "Select apps to uninstall")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                Spacer()

                Button(action: {
                    engine.showAppDeleteConfirmation = true
                }) {
                    Label("Move to Trash (\(engine.formattedSelectedAppsSize))", systemImage: "trash.fill")
                        .fontWeight(.semibold)
                }
                .buttonStyle(.borderedProminent)
                .tint(.red)
                .disabled(engine.selectedAppsTotalBytes == 0 || engine.isScanningApps)
            }
            .padding(.horizontal)
            .padding(.vertical, 10)
            .background(Color(NSColor.windowBackgroundColor))
        }
        .task {
            if engine.appItems.isEmpty {
                await engine.scanApps()
            }
        }
    }
}

// MARK: - App Row View
struct AppRowView: View {
    let app: AppItem
    @ObservedObject var engine: CleanerEngine

    var body: some View {
        HStack(spacing: 12) {
            // Checkbox
            if !app.isSystemApp {
                Toggle("", isOn: Binding(
                    get: { app.isSelected },
                    set: { _ in engine.toggleAppSelection(app.id) }
                ))
                .toggleStyle(.checkbox)
                .labelsHidden()
            } else {
                Image(systemName: "lock.fill")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .frame(width: 16)
            }

            // App Icon
            Image(nsImage: NSWorkspace.shared.icon(forFile: app.path))
                .resizable()
                .frame(width: 32, height: 32)

            // Info
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(app.name)
                        .fontWeight(.medium)
                    
                    if !app.version.isEmpty {
                        Text("v\(app.version)")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }

                    if app.isSystemApp {
                        Text("System")
                            .font(.caption2)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(Color.blue.opacity(0.15))
                            .foregroundStyle(.blue)
                            .clipShape(Capsule())
                    }
                }

                Text(app.path)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }

            Spacer()

            // Last Modified Date
            Text(app.formattedDate)
                .font(.caption2)
                .foregroundStyle(.secondary)
                .frame(width: 90, alignment: .trailing)

            // Size
            Text(app.formattedSize)
                .font(.system(.body, design: .monospaced))
                .fontWeight(.semibold)
                .frame(width: 85, alignment: .trailing)

            // Reveal in Finder Button
            Button(action: {
                engine.revealInFinder(path: app.path)
            }) {
                Image(systemName: "arrow.up.right.square")
                    .foregroundStyle(.secondary)
            }
            .buttonStyle(.plain)
            .help("Reveal in Finder")
        }
        .padding(.vertical, 4)
    }
}

// MARK: - Tab 3: Large Folders & Files View
struct LargeStorageTabView: View {
    @ObservedObject var engine: CleanerEngine
    let categoryFilters = ["All", "Folders Only", "Files Only"]
    let thresholds: [Int64] = [100, 300, 500, 1000, 2000]

    var body: some View {
        VStack(spacing: 0) {
            // Filter Bar
            HStack(spacing: 16) {
                Picker("Filter", selection: $engine.storageCategoryFilter) {
                    ForEach(categoryFilters, id: \.self) { f in
                        Text(f).tag(f)
                    }
                }
                .pickerStyle(.segmented)
                .frame(maxWidth: 280)

                HStack(spacing: 6) {
                    Text("Min Size:")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Picker("", selection: $engine.minSizeThresholdMB) {
                        ForEach(thresholds, id: \.self) { t in
                            Text(t >= 1000 ? "\(t/1000) GB" : "\(t) MB").tag(t)
                        }
                    }
                    .frame(width: 95)
                    .onChange(of: engine.minSizeThresholdMB) { _, _ in
                        Task { await engine.scanLargeStorage() }
                    }
                }

                Spacer()

                Button(action: {
                    Task { await engine.scanLargeStorage() }
                }) {
                    Label("Scan Large Items", systemImage: "arrow.clockwise")
                }
                .disabled(engine.isScanningLargeStorage)
            }
            .padding(.horizontal)
            .padding(.vertical, 8)
            .background(Color(NSColor.controlBackgroundColor).opacity(0.6))

            Divider()

            ZStack {
                if engine.largeStorageItems.isEmpty && !engine.isScanningLargeStorage {
                    EmptyStateView(title: "Find Heavy Folders & Files", subtitle: "Scans your home directory, Downloads, Documents, Desktop, and Library for large folders and installers.") {
                        Task { await engine.scanLargeStorage() }
                    }
                } else {
                    List {
                        ForEach(engine.filteredLargeStorageItems) { item in
                            LargeStorageRowView(item: item, engine: engine)
                        }
                    }
                    .listStyle(.inset(alternatesRowBackgrounds: true))
                }

                if engine.isScanningLargeStorage {
                    ScanOverlayView(progress: 0.5, status: "Analyzing directories & large files...")
                }
            }

            Divider()

            // Footer
            HStack {
                Text(engine.selectedLargeStorageTotalBytes > 0 ? "Selected: \(engine.formattedSelectedStorageSize)" : "Select items to move to Trash")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                Spacer()

                Button(action: {
                    engine.showStorageDeleteConfirmation = true
                }) {
                    Label("Move to Trash (\(engine.formattedSelectedStorageSize))", systemImage: "trash.fill")
                        .fontWeight(.semibold)
                }
                .buttonStyle(.borderedProminent)
                .tint(.red)
                .disabled(engine.selectedLargeStorageTotalBytes == 0 || engine.isScanningLargeStorage)
            }
            .padding(.horizontal)
            .padding(.vertical, 10)
            .background(Color(NSColor.windowBackgroundColor))
        }
        .task {
            if engine.largeStorageItems.isEmpty {
                await engine.scanLargeStorage()
            }
        }
    }
}

// MARK: - Large Storage Row View
struct LargeStorageRowView: View {
    let item: LargeStorageItem
    @ObservedObject var engine: CleanerEngine

    var body: some View {
        HStack(spacing: 12) {
            Toggle("", isOn: Binding(
                get: { item.isSelected },
                set: { _ in engine.toggleStorageItemSelection(item.id) }
            ))
            .toggleStyle(.checkbox)
            .labelsHidden()

            // Icon
            Image(systemName: item.iconName)
                .font(.system(size: 16))
                .frame(width: 28, height: 28)
                .background(item.isDirectory ? Color.blue.opacity(0.12) : Color.purple.opacity(0.12))
                .foregroundStyle(item.isDirectory ? Color.blue : Color.purple)
                .clipShape(RoundedRectangle(cornerRadius: 6))

            // Details
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 8) {
                    Text(item.name)
                        .fontWeight(.medium)

                    Text(item.kindDescription)
                        .font(.caption2)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Color(NSColor.separatorColor).opacity(0.3))
                        .clipShape(Capsule())
                }

                Text(item.path)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }

            Spacer()

            // Date
            Text(item.formattedDate)
                .font(.caption2)
                .foregroundStyle(.secondary)
                .frame(width: 90, alignment: .trailing)

            // Size
            Text(item.formattedSize)
                .font(.system(.body, design: .monospaced))
                .fontWeight(.semibold)
                .frame(width: 90, alignment: .trailing)

            // Reveal in Finder Button
            Button(action: {
                engine.revealInFinder(path: item.path)
            }) {
                Image(systemName: "arrow.up.right.square")
                    .foregroundStyle(.secondary)
            }
            .buttonStyle(.plain)
            .help("Reveal in Finder")
        }
        .padding(.vertical, 4)
    }
}

// MARK: - Dev Caches Item Row View
struct ItemRowView: View {
    let item: CleanItem
    @ObservedObject var engine: CleanerEngine
    let onShowDetail: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            if item.isDeletable {
                Toggle("", isOn: Binding(
                    get: { item.isSelected },
                    set: { _ in engine.toggleItem(item.id) }
                ))
                .toggleStyle(.checkbox)
                .labelsHidden()
            } else {
                Image(systemName: "lock.fill")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .frame(width: 16)
            }

            Image(systemName: item.iconName)
                .font(.system(size: 15))
                .frame(width: 28, height: 28)
                .background(item.tier.color.opacity(0.15))
                .foregroundStyle(item.tier.color)
                .clipShape(RoundedRectangle(cornerRadius: 6))

            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 8) {
                    Text(item.name)
                        .fontWeight(.medium)
                    
                    Text(item.category)
                        .font(.caption2)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Color(NSColor.separatorColor).opacity(0.3))
                        .clipShape(Capsule())
                }

                Text(item.path)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }

            Spacer()

            HStack(spacing: 4) {
                Image(systemName: item.tier.badgeIcon)
                    .font(.caption2)
                Text(item.tier.rawValue)
                    .font(.caption2)
                    .fontWeight(.semibold)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(item.tier.color.opacity(0.12))
            .foregroundStyle(item.tier.color)
            .clipShape(RoundedRectangle(cornerRadius: 6))

            Text(item.formattedSize)
                .font(.system(.body, design: .monospaced))
                .fontWeight(.semibold)
                .frame(width: 90, alignment: .trailing)

            Button(action: onShowDetail) {
                Image(systemName: "info.circle")
                    .foregroundStyle(.secondary)
            }
            .buttonStyle(.plain)

            Button(action: {
                engine.revealInFinder(path: item.path)
            }) {
                Image(systemName: "arrow.up.right.square")
                    .foregroundStyle(.secondary)
            }
            .buttonStyle(.plain)
            .help("Reveal in Finder")
        }
        .padding(.vertical, 4)
    }
}

// MARK: - Reusable Empty State View
struct EmptyStateView: View {
    let title: String
    let subtitle: String
    let onAction: () -> Void

    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: "sparkles")
                .font(.system(size: 48))
                .foregroundStyle(.blue)
            Text(title)
                .font(.title2)
                .fontWeight(.bold)
            Text(subtitle)
                .font(.body)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 420)
            Button("Start Scan Now") {
                onAction()
            }
            .buttonStyle(.borderedProminent)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

// MARK: - Reusable Scan Overlay
struct ScanOverlayView: View {
    let progress: Double
    let status: String

    var body: some View {
        ZStack {
            Color.black.opacity(0.15)
            VStack(spacing: 12) {
                ProgressView(value: progress)
                    .progressViewStyle(.linear)
                    .frame(width: 250)
                Text(status)
                    .font(.caption)
                    .fontWeight(.medium)
            }
            .padding(24)
            .background(.regularMaterial)
            .clipShape(RoundedRectangle(cornerRadius: 12))
            .shadow(radius: 10)
        }
    }
}

// MARK: - Reusable Clean Overlay
struct CleanOverlayView: View {
    let status: String

    var body: some View {
        ZStack {
            Color.black.opacity(0.25)
            VStack(spacing: 16) {
                ProgressView()
                    .scaleEffect(1.2)
                Text(status)
                    .font(.headline)
                Text("Reclaiming disk space biggest-first...")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .padding(28)
            .background(.regularMaterial)
            .clipShape(RoundedRectangle(cornerRadius: 14))
            .shadow(radius: 12)
        }
    }
}

// MARK: - Item Detail Sheet
struct ItemDetailSheet: View {
    let item: CleanItem
    @Environment(\.dismiss) var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 12) {
                Image(systemName: item.iconName)
                    .font(.title)
                    .foregroundStyle(item.tier.color)
                
                VStack(alignment: .leading) {
                    Text(item.name)
                        .font(.title3)
                        .fontWeight(.bold)
                    Text(item.category)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Text(item.formattedSize)
                    .font(.title2)
                    .fontWeight(.semibold)
            }

            Divider()

            VStack(alignment: .leading, spacing: 8) {
                Text("Location:")
                    .font(.caption)
                    .fontWeight(.semibold)
                    .foregroundStyle(.secondary)
                Text(item.path)
                    .font(.system(.caption, design: .monospaced))
                    .padding(8)
                    .background(Color(NSColor.textBackgroundColor))
                    .clipShape(RoundedRectangle(cornerRadius: 6))
            }

            VStack(alignment: .leading, spacing: 6) {
                Text("Safety Tier:")
                    .font(.caption)
                    .fontWeight(.semibold)
                    .foregroundStyle(.secondary)
                HStack {
                    Image(systemName: item.tier.badgeIcon)
                    Text("\(item.tier.rawValue) — \(item.tier.description)")
                }
                .font(.callout)
                .foregroundStyle(item.tier.color)
            }

            VStack(alignment: .leading, spacing: 6) {
                Text("What it contains:")
                    .font(.caption)
                    .fontWeight(.semibold)
                    .foregroundStyle(.secondary)
                Text(item.explanation)
                    .font(.callout)
            }

            VStack(alignment: .leading, spacing: 6) {
                Text("What regenerates:")
                    .font(.caption)
                    .fontWeight(.semibold)
                    .foregroundStyle(.secondary)
                Text(item.rebuildNote)
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            HStack {
                Spacer()
                Button("Done") {
                    dismiss()
                }
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(20)
        .frame(width: 480, height: 380)
    }
}

// MARK: - Confirmation Sheet for Dev Caches
struct CleanConfirmationSheet: View {
    @ObservedObject var engine: CleanerEngine
    @Environment(\.dismiss) var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 12) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .font(.system(size: 32))
                    .foregroundStyle(.orange)
                
                VStack(alignment: .leading, spacing: 2) {
                    Text("Confirm Storage Cleanup")
                        .font(.title3)
                        .fontWeight(.bold)
                    Text("The following items will be cleaned:")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            Divider()

            ScrollView {
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(engine.items.filter { $0.isSelected && $0.isDeletable }) { item in
                        HStack {
                            Image(systemName: item.tier.badgeIcon)
                                .foregroundStyle(item.tier.color)
                            Text(item.name)
                                .font(.callout)
                            Spacer()
                            Text(item.formattedSize)
                                .font(.system(.callout, design: .monospaced))
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                .padding(.vertical, 4)
            }
            .frame(maxHeight: 180)

            Divider()

            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Total Space to Reclaim:")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text(engine.formattedSelectedSize)
                        .font(.title2)
                        .fontWeight(.bold)
                        .foregroundStyle(.green)
                }

                Spacer()

                Button("Cancel") {
                    dismiss()
                }
                .keyboardShortcut(.cancelAction)

                Button("Proceed & Clean") {
                    dismiss()
                    Task {
                        await engine.cleanSelected()
                    }
                }
                .buttonStyle(.borderedProminent)
                .tint(.red)
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(20)
        .frame(width: 500, height: 360)
    }
}

// MARK: - Confirmation Sheet for App Deletion
struct AppDeleteConfirmationSheet: View {
    @ObservedObject var engine: CleanerEngine
    @Environment(\.dismiss) var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 12) {
                Image(systemName: "trash.circle.fill")
                    .font(.system(size: 32))
                    .foregroundStyle(.red)
                
                VStack(alignment: .leading, spacing: 2) {
                    Text("Move Applications to Trash?")
                        .font(.title3)
                        .fontWeight(.bold)
                    Text("The selected applications will be moved to macOS Trash:")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            Divider()

            ScrollView {
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(engine.appItems.filter { $0.isSelected }) { app in
                        HStack {
                            Image(nsImage: NSWorkspace.shared.icon(forFile: app.path))
                                .resizable()
                                .frame(width: 20, height: 20)
                            Text(app.name)
                                .font(.callout)
                            Spacer()
                            Text(app.formattedSize)
                                .font(.system(.callout, design: .monospaced))
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                .padding(.vertical, 4)
            }
            .frame(maxHeight: 180)

            Divider()

            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Reclaimable:")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text(engine.formattedSelectedAppsSize)
                        .font(.title2)
                        .fontWeight(.bold)
                        .foregroundStyle(.green)
                }

                Spacer()

                Button("Cancel") {
                    dismiss()
                }
                .keyboardShortcut(.cancelAction)

                Button("Move to Trash") {
                    dismiss()
                    Task {
                        await engine.deleteSelectedApps()
                    }
                }
                .buttonStyle(.borderedProminent)
                .tint(.red)
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(20)
        .frame(width: 480, height: 360)
    }
}

// MARK: - Confirmation Sheet for Storage Items Deletion
struct StorageDeleteConfirmationSheet: View {
    @ObservedObject var engine: CleanerEngine
    @Environment(\.dismiss) var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 12) {
                Image(systemName: "trash.circle.fill")
                    .font(.system(size: 32))
                    .foregroundStyle(.red)
                
                VStack(alignment: .leading, spacing: 2) {
                    Text("Move Selected Items to Trash?")
                        .font(.title3)
                        .fontWeight(.bold)
                    Text("These large folders or files will be moved to macOS Trash:")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            Divider()

            ScrollView {
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(engine.largeStorageItems.filter { $0.isSelected }) { item in
                        HStack {
                            Image(systemName: item.iconName)
                                .foregroundStyle(item.isDirectory ? .blue : .purple)
                            Text(item.name)
                                .font(.callout)
                                .lineLimit(1)
                            Spacer()
                            Text(item.formattedSize)
                                .font(.system(.callout, design: .monospaced))
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                .padding(.vertical, 4)
            }
            .frame(maxHeight: 180)

            Divider()

            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Total Reclaimable:")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text(engine.formattedSelectedStorageSize)
                        .font(.title2)
                        .fontWeight(.bold)
                        .foregroundStyle(.green)
                }

                Spacer()

                Button("Cancel") {
                    dismiss()
                }
                .keyboardShortcut(.cancelAction)

                Button("Move to Trash") {
                    dismiss()
                    Task {
                        await engine.deleteSelectedStorageItems()
                    }
                }
                .buttonStyle(.borderedProminent)
                .tint(.red)
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(20)
        .frame(width: 480, height: 360)
    }
}

// MARK: - Success Sheet
struct SuccessSheet: View {
    @ObservedObject var engine: CleanerEngine
    @Environment(\.dismiss) var dismiss

    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: "checkmark.seal.fill")
                .font(.system(size: 48))
                .foregroundStyle(.green)

            Text("Cleanup Finished!")
                .font(.title2)
                .fontWeight(.bold)

            Text("Successfully reclaimed:")
                .font(.subheadline)
                .foregroundStyle(.secondary)

            Text(ByteCountFormatter.string(fromByteCount: engine.lastReclaimedBytes, countStyle: .file))
                .font(.system(size: 36, weight: .heavy, design: .rounded))
                .foregroundStyle(.green)

            Text("Your data volume free space has been restored. Build caches will re-generate cleanly on demand.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal)

            Button("Done") {
                dismiss()
            }
            .buttonStyle(.borderedProminent)
            .keyboardShortcut(.defaultAction)
            .padding(.top, 8)
        }
        .padding(24)
        .frame(width: 420, height: 300)
    }
}
