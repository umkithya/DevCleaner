import 'package:flutter/material.dart';

enum AppTab {
  devCaches('Dev Caches', Icons.build_rounded),
  applications('Applications', Icons.apps_rounded),
  largeStorage('Large Folders & Files', Icons.folder_special_rounded);

  final String title;
  final IconData icon;
  const AppTab(this.title, this.icon);
}

enum CleanTier {
  free('Free', 'Rebuilds silently with no user-visible loss.', Colors.green, Icons.shield_rounded),
  cheap('Cheap', 'Rebuilds on next use (e.g. slow first reconnect or lost logs).', Colors.orange, Icons.warning_rounded),
  realLoss('Real Loss', 'Contains application state or downloads. Consent required.', Colors.red, Icons.delete_forever_rounded),
  protected('Protected', 'Irreplaceable toolchain, packages, or archives. Never deleted.', Colors.blue, Icons.lock_rounded);

  final String label;
  final String description;
  final Color color;
  final IconData icon;
  const CleanTier(this.label, this.description, this.color, this.icon);
}

class CleanItem {
  final String id;
  final String name;
  final String path;
  final String category;
  final CleanTier tier;
  int sizeBytes;
  bool isSelected;
  final bool isDeletable;
  final String explanation;
  final String rebuildNote;
  final IconData icon;

  CleanItem({
    required this.id,
    required this.name,
    required this.path,
    required this.category,
    required this.tier,
    this.sizeBytes = 0,
    this.isSelected = false,
    this.isDeletable = true,
    this.explanation = '',
    this.rebuildNote = '',
    this.icon = Icons.folder_rounded,
  });

  String get formattedSize => formatBytes(sizeBytes);
}

class AppItem {
  final String id;
  final String name;
  final String path;
  int sizeBytes;
  final DateTime? lastModified;
  final bool isSystemApp;
  bool isSelected;

  AppItem({
    required this.id,
    required this.name,
    required this.path,
    this.sizeBytes = 0,
    this.lastModified,
    this.isSystemApp = false,
    this.isSelected = false,
  });

  String get formattedSize => formatBytes(sizeBytes);
}

class LargeStorageItem {
  final String id;
  final String name;
  final String path;
  final bool isDirectory;
  int sizeBytes;
  final String kind;
  final DateTime? lastModified;
  bool isSelected;

  LargeStorageItem({
    required this.id,
    required this.name,
    required this.path,
    required this.isDirectory,
    this.sizeBytes = 0,
    required this.kind,
    this.lastModified,
    this.isSelected = false,
  });

  String get formattedSize => formatBytes(sizeBytes);

  IconData get icon {
    if (isDirectory) return Icons.folder_rounded;
    final lower = name.toLowerCase();
    if (lower.endsWith('.exe') || lower.endsWith('.msi')) return Icons.play_circle_filled_rounded;
    if (lower.endsWith('.zip') || lower.endsWith('.rar') || lower.endsWith('.7z') || lower.endsWith('.tar') || lower.endsWith('.gz')) {
      return Icons.archive_rounded;
    }
    if (lower.endsWith('.iso') || lower.endsWith('.img') || lower.endsWith('.dmg')) {
      return Icons.album_rounded;
    }
    if (lower.endsWith('.mp4') || lower.endsWith('.mov') || lower.endsWith('.mkv') || lower.endsWith('.avi')) {
      return Icons.video_file_rounded;
    }
    if (lower.endsWith('.apk') || lower.endsWith('.aab')) return Icons.android_rounded;
    return Icons.insert_drive_file_rounded;
  }
}

class DriveVolumeInfo {
  final String driveName;
  final int totalBytes;
  final int freeBytes;

  DriveVolumeInfo({
    required this.driveName,
    required this.totalBytes,
    required this.freeBytes,
  });

  int get usedBytes => totalBytes > freeBytes ? totalBytes - freeBytes : 0;
  double get usagePercentage => totalBytes > 0 ? usedBytes / totalBytes : 0.0;

  String get formattedFree => formatBytes(freeBytes);
  String get formattedTotal => formatBytes(totalBytes);
  String get formattedUsed => formatBytes(usedBytes);
}

String formatBytes(int bytes) {
  if (bytes <= 0) return '0 B';
  const suffixes = ['B', 'KB', 'MB', 'GB', 'TB'];
  var i = 0;
  double num = bytes.toDouble();
  while (num >= 1024 && i < suffixes.length - 1) {
    num /= 1024;
    i++;
  }
  return '${num.toStringAsFixed(num < 10 && i > 0 ? 1 : 0)} ${suffixes[i]}';
}
