# DevCleaner for macOS 🚀

A high-performance, ultra-lightweight native macOS storage cleaner built with **SwiftUI** and **Swift 6**.

Designed specifically for developers and power users on macOS to inspect, manage, and safely reclaim gigabytes of storage across **Developer Caches, Applications, and Large Folders/Files**.

---

## 🌟 Key Capabilities

### 1. 🛠 Developer Caches (Regeneration Safety Tiers)
- **🟢 Free Tier (Silent Rebuild)**: Xcode DerivedData, Gradle caches, CocoaPods, Homebrew, pip, and project `build/` & `.dart_tool/` folders.
- **🟠 Cheap Tier (Rebuilds on first use)**: iOS/watchOS DeviceSupport symbols, app update caches, and system/user logs.
- **🔴 Real Loss Tier (Explicit Consent)**: Simulator device app sandboxes (`xcrun simctl erase all`), unavailable simulators.
- **🔒 Protected Tier (Display only, NEVER deleted)**:
  - `~/.pub-cache` (Dart dependencies for offline builds)
  - `~/flutter` & `~/fvm` (Flutter SDK toolchains)
  - `~/Library/Developer/Xcode/Archives` (Crash dSYMs for App Store builds)
  - `~/Library/Application Support/MobileSync/Backup` (iOS device backups)

### 2. 📦 Big Applications Finder
- Scans `/Applications` and `~/Applications` for all installed `.app` packages.
- Calculates exact bundle sizes, displays app icon, version, and last modified date.
- Instant search filter by app name or bundle identifier.
- One-click **"Reveal in Finder"** or safely move unneeded apps to **Trash**.
- Automatic protection lock for macOS system applications.

### 3. 📁 Heavy Folders & Large Files Finder
- Analyzes disk consumers across `~`, `~/Library`, `~/Downloads`, `~/Documents`, `~/Desktop`, and `~/development`.
- Filters by **"Folders Only"** or **"Files Only"**.
- Configurable minimum size thresholds: **100 MB, 300 MB, 500 MB, 1 GB, 2 GB**.
- Identifies heavy installers, disk images, and media: `.dmg`, `.pkg`, `.apk`, `.aab`, `.zip`, `.mov`, `.mp4`.
- One-click **"Reveal in Finder"** to inspect or **"Move to Trash"**.

### 4. 💽 Accurate Data Volume Inspection
- Directly reads `/System/Volumes/Data` to prevent macOS's misleading `df -h /` sealed volume trap.
- Real-time gauge showing Free, Used, and Total storage.

---

## 📁 Installation & Launch

The app is built in release mode and available at:

- **Desktop**: `~/Desktop/DevCleaner.app`
- **Applications**: `~/Applications/DevCleaner.app`
- **Source Code**: `~/development/Projects/SwiftUI/DevCleanerMac/`

### Open via Terminal:
```bash
open -a DevCleaner
# or directly:
open ~/Desktop/DevCleaner.app
```

---

## 🛠 Rebuilding from Source

```bash
cd ~/development/Projects/SwiftUI/DevCleanerMac
./build_app.sh
```
