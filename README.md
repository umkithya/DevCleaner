# DevCleaner 🚀

An ultra-lightweight, high-performance developer storage cleaner for **macOS** and **Windows**.

Reclaim gigabytes of developer junk, intermediate build artifacts, package caches, and unneeded files without risking irreplaceable toolchains or project files.

---

## 💻 Platforms Supported

| Platform | Technology | Directory | Build Target |
|---|---|---|---|
| 🍎 **macOS** | Native SwiftUI & Swift 6 | Root (`/`) | `DevCleaner.app` / `.dmg` |
| 🪟 **Windows** | Flutter Desktop (Fluent M3) | `devcleaner_windows/` | `DevCleaner.exe` |

---

## 🌟 Common Architecture & Features

1. **🛠 Developer Caches (Regeneration Safety Tiers)**
   - **🟢 Free Tier (Silent Rebuild)**:
     - **macOS**: Xcode DerivedData, CocoaPods, Homebrew, Gradle caches, pip, and Flutter `build/` & `.dart_tool/` folders.
     - **Windows**: Gradle caches, NuGet package cache (`.nuget`), pip, npm-cache, Yarn, project `build\` & `.dart_tool\`, and `%TEMP%`.
   - **🟠 Cheap Tier (Rebuilds on first use)**:
     - **macOS**: iOS/watchOS DeviceSupport symbols, app update caches, and system/user logs.
     - **Windows**: Visual Studio component cache, Windows user-mode crash dumps.
   - **🔒 Protected Tier (Display only, NEVER deleted)**:
     - Dart Pub Cache (`.pub-cache`)
     - Flutter SDK toolchains
     - Xcode Archives & iOS device backups

2. **📦 Installed Applications Finder**
   - Scans `/Applications` (macOS) or `C:\Program Files` & `AppData\Programs` (Windows).
   - Real-time search filter and exact bundle/folder size calculation.
   - One-click **"Reveal in Finder"** / **"Open in File Explorer"**.

3. **📁 Heavy Folders & Large Files**
   - Discovers heavy disk consumers across user home directories.
   - Configurable minimum size thresholds: **100 MB, 300 MB, 500 MB, 1 GB, 2 GB**.
   - Categorizes installers and heavy media (`.dmg`, `.pkg`, `.exe`, `.msi`, `.apk`, `.zip`, `.mp4`).

4. **💽 Accurate Real Volume Inspection**
   - **macOS**: Monitors `/System/Volumes/Data` directly to prevent the misleading sealed volume trap.
   - **Windows**: Inspects `Local Disk (C:)` volume metrics in real-time.

---

## 🛠 Building

### macOS Native App:
```bash
./build_app.sh
```

### Windows Flutter App:
```powershell
cd devcleaner_windows
flutter run -d windows
# Build release:
flutter build windows --release
```
