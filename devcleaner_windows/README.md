# DevCleaner for Windows (Flutter Desktop) 🪟

A modern Windows 11 Fluent-inspired developer storage cleaner built with **Flutter Desktop & Dart**.

Designed specifically for Windows developers working with **Visual Studio, Android/Gradle, .NET, Node.js, Python, and Flutter/Dart**.

---

## 🌟 Windows Features

1. **🛠 Windows Dev Caches (Safety Tiers)**
   - **🟢 Free Tier (Silent Rebuild)**:
     - Gradle caches (`%USERPROFILE%\.gradle\caches`)
     - NuGet package cache (`%USERPROFILE%\.nuget\packages`)
     - Pip cache (`%LOCALAPPDATA%\pip\cache`)
     - npm & Yarn caches (`%APPDATA%\npm-cache`, `%LOCALAPPDATA%\Yarn\Cache`)
     - Project `build\` and `.dart_tool\` folders (in `C:\Projects`, `%USERPROFILE%\Projects`, etc.)
     - Windows temporary files (`%TEMP%`)
   - **🟠 Cheap Tier (Rebuilds on first use)**:
     - Visual Studio Component Cache (`%LOCALAPPDATA%\Microsoft\VisualStudio\Packages`)
     - Windows user-mode crash dumps (`%LOCALAPPDATA%\CrashDumps`)
   - **🔒 Protected Tier (Display only, NEVER deleted)**:
     - Dart Pub Cache (`%LOCALAPPDATA%\Pub\Cache` or `%USERPROFILE%\.pub-cache`)
     - Flutter SDK toolchain

2. **📦 Installed Applications Finder**
   - Scans `C:\Program Files`, `C:\Program Files (x86)`, and `%LOCALAPPDATA%\Programs`.
   - Real-time search filter by app name.
   - Shows program size and last modified date.
   - One-click **"Open in File Explorer"** button.

3. **📁 Heavy Folders & Files**
   - Scans `%USERPROFILE%` (`Downloads`, `Documents`, `Desktop`, `Videos`, `AppData`).
   - Configurable minimum size thresholds: **100 MB, 300 MB, 500 MB, 1 GB, 2 GB**.
   - Identifies installers and disk images (`.exe`, `.msi`, `.iso`, `.zip`, `.mp4`).

4. **💽 Drive C: Storage Gauge**
   - Live query of `Local Disk (C:)` volume metrics with animated usage meter.

---

## 🛠 How to Build on Windows

### Prerequisites
- [Flutter SDK](https://docs.flutter.dev/get-started/install/windows) (version 3.13+)
- [Visual Studio 2022](https://visualstudio.microsoft.com/) with **"Desktop development with C++"** workload installed.

### Run in Debug Mode:
```powershell
flutter run -d windows
```

### Build Production Release:
```powershell
flutter build windows --release
```

The compiled native executable will be generated at:
```
build\windows\x64\runner\Release\DevCleaner.exe
```
