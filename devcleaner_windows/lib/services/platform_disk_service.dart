import 'dart:io';
import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import '../models/clean_models.dart';

class PlatformDiskService {
  static final PlatformDiskService instance = PlatformDiskService._();
  PlatformDiskService._();

  bool get isWindows => Platform.isWindows;

  String get userHome {
    if (isWindows) {
      return Platform.environment['USERPROFILE'] ?? 'C:\\Users\\Default';
    }
    return Platform.environment['HOME'] ?? '/Users';
  }

  String get localAppData {
    if (isWindows) {
      return Platform.environment['LOCALAPPDATA'] ?? p.join(userHome, 'AppData', 'Local');
    }
    return p.join(userHome, 'Library', 'Caches');
  }

  String get appData {
    if (isWindows) {
      return Platform.environment['APPDATA'] ?? p.join(userHome, 'AppData', 'Roaming');
    }
    return p.join(userHome, 'Library', 'Application Support');
  }

  String get tempDir {
    if (isWindows) {
      return Platform.environment['TEMP'] ?? p.join(localAppData, 'Temp');
    }
    return '/tmp';
  }

  /// Retrieves Drive C: or system volume capacity
  Future<DriveVolumeInfo> getDriveVolumeInfo() async {
    try {
      if (isWindows) {
        final result = await Process.run('powershell', [
          '-NoProfile',
          '-Command',
          'Get-CimInstance Win32_LogicalDisk -Filter "DeviceID=\'C:\'" | Select-Object -Property Size,FreeSpace | ConvertTo-Json'
        ]);
        if (result.exitCode == 0 && result.stdout.toString().contains('Size')) {
          final out = result.stdout.toString();
          final sizeMatch = RegExp(r'"Size":\s*(\d+)').firstMatch(out);
          final freeMatch = RegExp(r'"FreeSpace":\s*(\d+)').firstMatch(out);
          if (sizeMatch != null && freeMatch != null) {
            final total = int.tryParse(sizeMatch.group(1)!) ?? 0;
            final free = int.tryParse(freeMatch.group(1)!) ?? 0;
            return DriveVolumeInfo(
              driveName: 'Local Disk (C:)',
              totalBytes: total,
              freeBytes: free,
            );
          }
        }
      } else {
        final result = await Process.run('df', ['-k', '/System/Volumes/Data']);
        if (result.exitCode == 0) {
          final lines = result.stdout.toString().trim().split('\n');
          if (lines.length >= 2) {
            final tokens = lines.last.split(RegExp(r'\s+'));
            if (tokens.length >= 4) {
              final total = (int.tryParse(tokens[1]) ?? 0) * 1024;
              final free = (int.tryParse(tokens[3]) ?? 0) * 1024;
              return DriveVolumeInfo(
                driveName: 'System Data Volume',
                totalBytes: total,
                freeBytes: free,
              );
            }
          }
        }
      }
    } catch (_) {}

    return DriveVolumeInfo(
      driveName: isWindows ? 'Local Disk (C:)' : 'System Volume',
      totalBytes: 500 * 1024 * 1024 * 1024,
      freeBytes: 80 * 1024 * 1024 * 1024,
    );
  }

  /// Calculates directory size in bytes
  Future<int> calculateDirectorySize(String path) async {
    final dir = Directory(path);
    if (!await dir.exists()) return 0;

    int total = 0;
    try {
      await for (final entity in dir.list(recursive: true, followLinks: false)) {
        if (entity is File) {
          try {
            total += await entity.length();
          } catch (_) {}
        }
      }
    } catch (_) {}
    return total;
  }

  /// Scans developer build caches, package managers, and temp files
  Future<List<CleanItem>> scanDevCaches({List<String>? projectRoots}) async {
    final List<CleanItem> items = [];

    // Standard candidates based on OS
    final List<Map<String, dynamic>> candidates = isWindows
        ? [
            // Windows Free Tier
            {
              'name': 'Python UV Cache',
              'path': p.join(localAppData, 'uv', 'cache'),
              'category': 'Python',
              'tier': CleanTier.free,
              'icon': Icons.terminal_rounded,
              'explanation': 'Cached Python packages and wheels from uv.',
              'rebuild': 'Silently rebuilds upon uv pip/run.'
            },
            {
              'name': 'Dart Analysis Server Cache',
              'path': p.join(localAppData, '.dartServer'),
              'category': 'Flutter / Dart',
              'tier': CleanTier.free,
              'icon': Icons.handyman_rounded,
              'explanation': 'AST indexes and symbol caches for Dart & Flutter.',
              'rebuild': 'Silently re-indexes on project open.'
            },
            {
              'name': 'Gradle Caches',
              'path': p.join(userHome, '.gradle', 'caches'),
              'category': 'Android / Gradle',
              'tier': CleanTier.free,
              'icon': Icons.android_rounded,
              'explanation': 'Cached dependencies, wrapper jars, and build cache.',
              'rebuild': 'Automatically re-downloads dependencies on next build.'
            },
            {
              'name': 'Android Tools Cache',
              'path': p.join(userHome, '.android', 'cache'),
              'category': 'Android / Gradle',
              'tier': CleanTier.free,
              'icon': Icons.terminal_rounded,
              'explanation': 'Temporary Android SDK and emulator cache.',
              'rebuild': 'Silently recreates on emulator launch.'
            },
            {
              'name': 'NuGet Package Cache',
              'path': p.join(userHome, '.nuget', 'packages'),
              'category': '.NET / C#',
              'tier': CleanTier.free,
              'icon': Icons.layers_rounded,
              'explanation': 'Cached NuGet package assemblies and tools.',
              'rebuild': 'Re-downloads upon dotnet restore.'
            },
            {
              'name': 'NuGet HTTP Cache',
              'path': p.join(localAppData, 'NuGet', 'v3-cache'),
              'category': '.NET / C#',
              'tier': CleanTier.free,
              'icon': Icons.layers_rounded,
              'explanation': 'Cached NuGet v3 HTTP query responses.',
              'rebuild': 'Re-downloads silently during restore.'
            },
            {
              'name': 'Pip Package Cache',
              'path': p.join(localAppData, 'pip', 'cache'),
              'category': 'Python',
              'tier': CleanTier.free,
              'icon': Icons.code_rounded,
              'explanation': 'Downloaded Python wheel cache.',
              'rebuild': 'Re-downloads packages on pip install.'
            },
            {
              'name': 'npm Cache',
              'path': p.join(appData, 'npm-cache'),
              'category': 'Node.js',
              'tier': CleanTier.free,
              'icon': Icons.javascript_rounded,
              'explanation': 'Cached tarballs from npm registry (Roaming).',
              'rebuild': 'Re-downloads packages silently on npm install.'
            },
            {
              'name': 'npm Local Cache',
              'path': p.join(localAppData, 'npm-cache'),
              'category': 'Node.js',
              'tier': CleanTier.free,
              'icon': Icons.javascript_rounded,
              'explanation': 'Cached tarballs from npm registry (Local).',
              'rebuild': 'Re-downloads packages silently on npm install.'
            },
            {
              'name': 'Yarn Cache',
              'path': p.join(localAppData, 'Yarn', 'Cache'),
              'category': 'Node.js',
              'tier': CleanTier.free,
              'icon': Icons.data_object_rounded,
              'explanation': 'Cached Yarn packages.',
              'rebuild': 'Re-downloads on yarn install.'
            },
            {
              'name': 'pnpm Store Cache',
              'path': p.join(localAppData, 'pnpm', 'store'),
              'category': 'Node.js',
              'tier': CleanTier.free,
              'icon': Icons.data_object_rounded,
              'explanation': 'Content-addressable pnpm package store.',
              'rebuild': 'Re-downloads on pnpm install.'
            },
            {
              'name': 'node-gyp Cache',
              'path': p.join(localAppData, 'node-gyp', 'Cache'),
              'category': 'Node.js',
              'tier': CleanTier.free,
              'icon': Icons.data_object_rounded,
              'explanation': 'Native C++ headers for Node.js native addons.',
              'rebuild': 'Re-downloads when rebuilding native packages.'
            },
            {
              'name': 'Windows Temp Files',
              'path': tempDir,
              'category': 'System',
              'tier': CleanTier.free,
              'icon': Icons.cleaning_services_rounded,
              'explanation': 'Temporary installer files and runtime scratch files.',
              'rebuild': 'Fresh temporary files are created automatically.'
            },
            // Windows Cheap Tier
            {
              'name': 'VS Code Workspace Storage',
              'path': p.join(appData, 'Code', 'User', 'workspaceStorage'),
              'category': 'App Caches',
              'tier': CleanTier.cheap,
              'icon': Icons.code_rounded,
              'explanation': 'Cached workspace states, editor indexes, and search cache.',
              'rebuild': 'Silently re-indexes on workspace open.'
            },
            {
              'name': 'VS Code Cached Data',
              'path': p.join(appData, 'Code', 'CachedData'),
              'category': 'App Caches',
              'tier': CleanTier.cheap,
              'icon': Icons.code_rounded,
              'explanation': 'Compiled V8 code caches for VS Code extensions.',
              'rebuild': 'Regenerates automatically on launch.'
            },
            {
              'name': 'Claude Desktop Cache',
              'path': p.join(appData, 'Claude', 'Cache'),
              'category': 'App Caches',
              'tier': CleanTier.cheap,
              'icon': Icons.chat_bubble_rounded,
              'explanation': 'Cached conversation assets and desktop app cache.',
              'rebuild': 'Re-downloads on app open.'
            },
            {
              'name': 'Playwright Browsers Cache',
              'path': p.join(localAppData, 'ms-playwright'),
              'category': 'App Caches',
              'tier': CleanTier.cheap,
              'icon': Icons.web_rounded,
              'explanation': 'Downloaded headless browsers for automated testing.',
              'rebuild': 'Re-installs on npx playwright install.'
            },
            {
              'name': 'Chrome Browser Cache',
              'path': p.join(localAppData, 'Google', 'Chrome', 'User Data', 'Default', 'Cache'),
              'category': 'App Caches',
              'tier': CleanTier.cheap,
              'icon': Icons.public_rounded,
              'explanation': 'Cached web pages, images, and script assets.',
              'rebuild': 'Re-downloads during browsing.'
            },
            {
              'name': 'Edge Browser Cache',
              'path': p.join(localAppData, 'Microsoft', 'Edge', 'User Data', 'Default', 'Cache'),
              'category': 'App Caches',
              'tier': CleanTier.cheap,
              'icon': Icons.public_rounded,
              'explanation': 'Cached web pages, images, and script assets.',
              'rebuild': 'Re-downloads during browsing.'
            },
            {
              'name': 'Visual Studio Component Cache',
              'path': p.join(localAppData, 'Microsoft', 'VisualStudio', 'Packages'),
              'category': 'Visual Studio',
              'tier': CleanTier.cheap,
              'icon': Icons.window_rounded,
              'explanation': 'Cached extension and installer components.',
              'rebuild': 'Re-downloads when modifying Visual Studio components.'
            },
            {
              'name': 'Windows Crash Dumps',
              'path': p.join(localAppData, 'CrashDumps'),
              'category': 'System',
              'tier': CleanTier.cheap,
              'icon': Icons.bug_report_rounded,
              'explanation': 'User-mode crash dump memory files.',
              'rebuild': 'Cleared diagnostic reports.'
            },
            // Windows Real Loss Tier
            {
              'name': 'Android Emulator System Images',
              'path': p.join(localAppData, 'Android', 'Sdk', 'system-images'),
              'category': 'Android / Gradle',
              'tier': CleanTier.realLoss,
              'icon': Icons.phone_android_rounded,
              'explanation': 'Operating system images for Android emulators.',
              'rebuild': 'Re-download via Android Studio SDK Manager.'
            },
            {
              'name': 'Android Virtual Devices (AVD)',
              'path': p.join(userHome, '.android', 'avd'),
              'category': 'Android / Gradle',
              'tier': CleanTier.realLoss,
              'icon': Icons.phone_android_rounded,
              'explanation': 'Created Android virtual device instances and disk state.',
              'rebuild': 'Recreate in Android Studio Device Manager.'
            },
            {
              'name': 'Ollama Local AI Models',
              'path': p.join(userHome, '.ollama', 'models'),
              'category': 'AI Models',
              'tier': CleanTier.realLoss,
              'icon': Icons.psychology_rounded,
              'explanation': 'Locally downloaded LLM model weights (Llama, Mistral, etc.).',
              'rebuild': 'Re-pull via "ollama pull <model>".'
            },
            {
              'name': 'Hugging Face Hub Cache',
              'path': p.join(userHome, '.cache', 'huggingface', 'hub'),
              'category': 'AI Models',
              'tier': CleanTier.realLoss,
              'icon': Icons.psychology_rounded,
              'explanation': 'Downloaded machine learning models and datasets.',
              'rebuild': 'Re-downloads upon script run.'
            },
            {
              'name': 'Docker Desktop WSL Data',
              'path': p.join(localAppData, 'Docker', 'wsl'),
              'category': 'Docker',
              'tier': CleanTier.realLoss,
              'icon': Icons.inventory_2_rounded,
              'explanation': 'WSL2 virtual disk holding Docker images and volumes.',
              'rebuild': 'Run "docker system prune -a --volumes" or restart Docker.'
            },
            // Windows Protected Tier
            {
              'name': 'Dart Pub Cache',
              'path': p.join(localAppData, 'Pub', 'Cache'),
              'category': 'Protected',
              'tier': CleanTier.protected,
              'icon': Icons.lock_rounded,
              'explanation': 'Dart & Flutter package repository. Preserves offline builds.',
              'rebuild': 'Protected: NEVER deleted.'
            },
            {
              'name': 'Flutter SDK',
              'path': p.join(userHome, 'flutter'),
              'category': 'Protected',
              'tier': CleanTier.protected,
              'icon': Icons.lock_rounded,
              'explanation': 'Flutter framework toolchain.',
              'rebuild': 'Protected: NEVER deleted.'
            },
            {
              'name': 'FVM Versions',
              'path': p.join(userHome, 'fvm'),
              'category': 'Protected',
              'tier': CleanTier.protected,
              'icon': Icons.lock_rounded,
              'explanation': 'Cached Flutter Version Manager toolchains.',
              'rebuild': 'Protected: NEVER deleted.'
            },
          ]
        : [
            // macOS Candidates
            {
              'name': 'Gradle Caches',
              'path': p.join(userHome, '.gradle', 'caches'),
              'category': 'Android / Gradle',
              'tier': CleanTier.free,
              'icon': Icons.android_rounded,
              'explanation': 'Downloaded dependencies and transform caches.',
              'rebuild': 'Automatically re-downloads dependencies on next build.'
            },
            {
              'name': 'Xcode DerivedData',
              'path': p.join(userHome, 'Library', 'Developer', 'Xcode', 'DerivedData'),
              'category': 'Xcode',
              'tier': CleanTier.free,
              'icon': Icons.build_rounded,
              'explanation': 'Intermediate compiler build objects.',
              'rebuild': 'Rebuilds silently on compilation.'
            },
            {
              'name': 'CocoaPods Cache',
              'path': p.join(userHome, 'Library', 'Caches', 'CocoaPods'),
              'category': 'Package Managers',
              'tier': CleanTier.free,
              'icon': Icons.archive_rounded,
              'explanation': 'Downloaded spec tarballs.',
              'rebuild': 'Re-downloads upon pod install.'
            },
            {
              'name': 'Homebrew Cache',
              'path': p.join(userHome, 'Library', 'Caches', 'Homebrew'),
              'category': 'Package Managers',
              'tier': CleanTier.free,
              'icon': Icons.coffee_rounded,
              'explanation': 'Downloaded bottle packages.',
              'rebuild': 'Re-downloads if bottles needed again.'
            },
            {
              'name': 'Dart Pub Cache',
              'path': p.join(userHome, '.pub-cache'),
              'category': 'Protected',
              'tier': CleanTier.protected,
              'icon': Icons.lock_rounded,
              'explanation': 'Dart & Flutter packages. Preserves offline builds.',
              'rebuild': 'Protected: NEVER deleted.'
            },
          ];

    for (final c in candidates) {
      final path = c['path'] as String;
      final tier = c['tier'] as CleanTier;
      final size = await calculateDirectorySize(path);

      if (size > 0 || tier == CleanTier.protected) {
        final isSelectable = tier != CleanTier.protected;
        items.add(CleanItem(
          id: path,
          name: c['name'] as String,
          path: path,
          category: c['category'] as String,
          tier: tier,
          sizeBytes: size,
          isSelected: (tier == CleanTier.free || tier == CleanTier.cheap) && isSelectable,
          isDeletable: isSelectable,
          explanation: c['explanation'] as String,
          rebuildNote: c['rebuild'] as String,
          icon: c['icon'] as IconData,
        ));
      }
    }

    // Discover project build/ and .dart_tool/ directories
    final searchRoots = projectRoots ??
        (isWindows
            ? [
                p.join('C:', 'Projects'),
                p.join(userHome, 'Projects'),
                p.join(userHome, 'Documents'),
                p.join(userHome, 'development')
              ]
            : [
                p.join(userHome, 'development'),
                p.join(userHome, 'Projects'),
                p.join(userHome, 'Documents')
              ]);

    for (final root in searchRoots) {
      final rootDir = Directory(root);
      if (!await rootDir.exists()) continue;

      try {
        await for (final entity in rootDir.list(recursive: false)) {
          if (entity is Directory) {
            // Check subfolders
            final buildDir = Directory(p.join(entity.path, 'build'));
            if (await buildDir.exists()) {
              final size = await calculateDirectorySize(buildDir.path);
              if (size > 10 * 1024 * 1024) {
                final projectName = p.basename(entity.path);
                items.add(CleanItem(
                  id: buildDir.path,
                  name: '$projectName/build',
                  path: buildDir.path,
                  category: 'Project Build',
                  tier: CleanTier.free,
                  sizeBytes: size,
                  isSelected: true,
                  isDeletable: true,
                  explanation: 'Build artifacts for $projectName.',
                  rebuildNote: 'Cold compile on next build.',
                  icon: Icons.precision_manufacturing_rounded,
                ));
              }
            }

            final dartToolDir = Directory(p.join(entity.path, '.dart_tool'));
            if (await dartToolDir.exists()) {
              final size = await calculateDirectorySize(dartToolDir.path);
              if (size > 5 * 1024 * 1024) {
                final projectName = p.basename(entity.path);
                items.add(CleanItem(
                  id: dartToolDir.path,
                  name: '$projectName/.dart_tool',
                  path: dartToolDir.path,
                  category: 'Project Build',
                  tier: CleanTier.free,
                  sizeBytes: size,
                  isSelected: true,
                  isDeletable: true,
                  explanation: 'Dart compiler toolchain state for $projectName.',
                  rebuildNote: 'Regenerates upon flutter pub get.',
                  icon: Icons.handyman_rounded,
                ));
              }
            }
          }
        }
      } catch (_) {}
    }

    // Telegram Desktop Media Cache (preserves login session & databases)
    final telegramSize = await calculateTelegramCacheSize();
    if (telegramSize > 0) {
      items.add(CleanItem(
        id: 'TELEGRAM_MEDIA_CACHE',
        name: 'Telegram Media Cache',
        path: 'TELEGRAM_MEDIA_CACHE',
        category: 'App Caches',
        tier: CleanTier.cheap,
        sizeBytes: telegramSize,
        isSelected: true,
        isDeletable: true,
        explanation: 'Cached photos, videos, and stickers. Preserves all accounts & messages.',
        rebuildNote: 'Re-downloads automatically on demand from Telegram cloud.',
        icon: Icons.send_rounded,
      ));
    }

    items.sort((a, b) => b.sizeBytes.compareTo(a.sizeBytes));
    return items;
  }

  List<String> _telegramCacheDirectories() {
    if (isWindows) {
      final tdata = p.join(appData, 'Telegram Desktop', 'tdata');
      final dir = Directory(tdata);
      if (!dir.existsSync()) return [];
      final dirs = <String>[];
      try {
        for (final entity in dir.listSync(followLinks: false)) {
          if (entity is Directory) {
            final name = p.basename(entity.path);
            if (name.startsWith('user_data') || name == 'temp' || name == 'emoji') {
              dirs.add(entity.path);
            }
          }
        }
      } catch (_) {}
      return dirs;
    } else {
      final appstore = p.join(
        userHome,
        'Library',
        'Group Containers',
        '6N38VWS5BX.ru.keepcoder.Telegram',
        'appstore',
      );
      final dir = Directory(appstore);
      if (!dir.existsSync()) return [];
      final dirs = <String>[];
      try {
        for (final entity in dir.listSync(followLinks: false)) {
          if (entity is Directory) {
            final name = p.basename(entity.path);
            if (name.startsWith('account-')) {
              final mediaPath = p.join(entity.path, 'postbox', 'media');
              if (Directory(mediaPath).existsSync()) {
                dirs.add(mediaPath);
              }
            } else if (name == 'trlottie-animations' || name == 'temp' || name == 'logs') {
              dirs.add(entity.path);
            }
          }
        }
      } catch (_) {}
      return dirs;
    }
  }

  /// Calculates Telegram media cache size without touching login data
  Future<int> calculateTelegramCacheSize() async {
    int total = 0;
    for (final dirPath in _telegramCacheDirectories()) {
      total += await calculateDirectorySize(dirPath);
    }
    return total;
  }

  /// Clears Telegram media cache directories while preserving session data
  Future<void> clearTelegramMediaCache() async {
    for (final dirPath in _telegramCacheDirectories()) {
      final dir = Directory(dirPath);
      if (!await dir.exists()) continue;
      try {
        await for (final sub in dir.list(followLinks: false)) {
          try {
            await sub.delete(recursive: true);
          } catch (_) {}
        }
      } catch (_) {}
    }
  }

  /// Scans installed applications
  Future<List<AppItem>> scanApplications() async {
    final List<AppItem> apps = [];
    final targetDirs = isWindows
        ? [
            r'C:\Program Files',
            r'C:\Program Files (x86)',
            p.join(localAppData, 'Programs'),
          ]
        : [
            '/Applications',
            p.join(userHome, 'Applications'),
          ];

    for (final dirPath in targetDirs) {
      final dir = Directory(dirPath);
      if (!await dir.exists()) continue;

      try {
        await for (final entity in dir.list(followLinks: false)) {
          if (entity is Directory) {
            final name = p.basename(entity.path);
            if (name.startsWith('.')) continue;

            final size = await calculateDirectorySize(entity.path);
            if (size > 10 * 1024 * 1024) {
              DateTime? modDate;
              try {
                final stat = await entity.stat();
                modDate = stat.modified;
              } catch (_) {}

              apps.add(AppItem(
                id: entity.path,
                name: isWindows ? name : name.replaceAll('.app', ''),
                path: entity.path,
                sizeBytes: size,
                lastModified: modDate,
                isSystemApp: entity.path.contains('Windows') || entity.path.contains('/System/'),
              ));
            }
          }
        }
      } catch (_) {}
    }

    apps.sort((a, b) => b.sizeBytes.compareTo(a.sizeBytes));
    return apps;
  }

  /// Scans large folders and standalone large files
  Future<List<LargeStorageItem>> scanLargeStorage({
    int minFolderSizeBytes = 300 * 1024 * 1024,
    int minFileSizeBytes = 80 * 1024 * 1024,
  }) async {
    final List<LargeStorageItem> results = [];
    final scanTargets = [
      userHome,
      p.join(userHome, 'Downloads'),
      p.join(userHome, 'Documents'),
      p.join(userHome, 'Desktop'),
      p.join(userHome, 'Videos'),
      isWindows ? localAppData : p.join(userHome, 'Library'),
    ];

    final scannedPaths = <String>{};

    for (final target in scanTargets) {
      final dir = Directory(target);
      if (!await dir.exists()) continue;

      try {
        await for (final entity in dir.list(followLinks: false)) {
          final path = entity.path;
          if (scannedPaths.contains(path)) continue;
          scannedPaths.add(path);

          final name = p.basename(path);
          if (name.startsWith('.') && name != '.gradle' && name != '.nuget') continue;

          if (entity is Directory) {
            final size = await calculateDirectorySize(path);
            if (size >= minFolderSizeBytes) {
              DateTime? modDate;
              try {
                final stat = await entity.stat();
                modDate = stat.modified;
              } catch (_) {}

              results.add(LargeStorageItem(
                id: path,
                name: name,
                path: path,
                isDirectory: true,
                sizeBytes: size,
                kind: 'Folder',
                lastModified: modDate,
              ));
            }
          } else if (entity is File) {
            try {
              final len = await entity.length();
              if (len >= minFileSizeBytes) {
                final stat = await entity.stat();
                final ext = p.extension(path).replaceAll('.', '').toUpperCase();
                results.add(LargeStorageItem(
                  id: path,
                  name: name,
                  path: path,
                  isDirectory: false,
                  sizeBytes: len,
                  kind: ext.isEmpty ? 'File' : '$ext File',
                  lastModified: stat.modified,
                ));
              }
            } catch (_) {}
          }
        }
      } catch (_) {}
    }

    results.sort((a, b) => b.sizeBytes.compareTo(a.sizeBytes));
    return results;
  }

  /// Cleans an item
  Future<void> cleanItem(CleanItem item) async {
    if (item.path == 'TELEGRAM_MEDIA_CACHE') {
      await clearTelegramMediaCache();
      return;
    }
    if (isWindows && item.path.endsWith(p.join('Docker', 'wsl'))) {
      try {
        await Process.run('docker', ['system', 'prune', '-a', '--volumes', '-f']);
      } catch (_) {}
    }
    final dir = Directory(item.path);
    if (await dir.exists()) {
      try {
        await for (final sub in dir.list(followLinks: false)) {
          try {
            await sub.delete(recursive: true);
          } catch (_) {}
        }
      } catch (_) {}
    }
  }

  /// Deletes a file or directory
  Future<void> deleteStorageItem(String path) async {
    final type = await FileSystemEntity.type(path);
    if (type == FileSystemEntityType.directory) {
      await Directory(path).delete(recursive: true);
    } else if (type == FileSystemEntityType.file) {
      await File(path).delete();
    }
  }

  /// Opens the file or folder in File Explorer / Finder
  void openInFileManager(String path) {
    final resolvedPath = path == 'TELEGRAM_MEDIA_CACHE'
        ? (isWindows
            ? p.join(appData, 'Telegram Desktop', 'tdata')
            : p.join(
                userHome,
                'Library',
                'Group Containers',
                '6N38VWS5BX.ru.keepcoder.Telegram',
                'appstore',
              ))
        : path;
    if (isWindows) {
      Process.run('explorer.exe', ['/select,', resolvedPath]);
    } else {
      Process.run('open', ['-R', resolvedPath]);
    }
  }
}
