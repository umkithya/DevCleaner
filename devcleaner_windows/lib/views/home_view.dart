import 'package:flutter/material.dart';
import '../models/clean_models.dart';
import '../services/platform_disk_service.dart';
import '../theme/app_theme.dart';

class HomeView extends StatefulWidget {
  const HomeView({super.key});

  @override
  State<HomeView> createState() => _HomeViewState();
}

class _HomeViewState extends State<HomeView> {
  final _service = PlatformDiskService.instance;

  AppTab _currentTab = AppTab.devCaches;
  DriveVolumeInfo _volumeInfo = DriveVolumeInfo(
    driveName: 'Scanning...',
    totalBytes: 1,
    freeBytes: 1,
  );

  // Tab 1 state
  List<CleanItem> _devItems = [];
  bool _isScanningDev = false;
  bool _isCleaningDev = false;
  String _devFilter = 'All';

  // Tab 2 state
  List<AppItem> _appItems = [];
  bool _isScanningApps = false;
  String _appSearch = '';

  // Tab 3 state
  List<LargeStorageItem> _largeItems = [];
  bool _isScanningLarge = false;
  String _largeCategoryFilter = 'All';
  int _minSizeMB = 300;

  @override
  void initState() {
    super.initState();
    _loadAll();
  }

  Future<void> _loadAll() async {
    await _refreshVolume();
    await _scanDevCaches();
  }

  Future<void> _refreshVolume() async {
    final info = await _service.getDriveVolumeInfo();
    if (mounted) setState(() => _volumeInfo = info);
  }

  Future<void> _scanDevCaches() async {
    setState(() => _isScanningDev = true);
    final items = await _service.scanDevCaches();
    if (mounted) {
      setState(() {
        _devItems = items;
        _isScanningDev = false;
      });
      _refreshVolume();
    }
  }

  Future<void> _scanApps() async {
    setState(() => _isScanningApps = true);
    final apps = await _service.scanApplications();
    if (mounted) {
      setState(() {
        _appItems = apps;
        _isScanningApps = false;
      });
      _refreshVolume();
    }
  }

  Future<void> _scanLargeStorage() async {
    setState(() => _isScanningLarge = true);
    final items = await _service.scanLargeStorage(minFolderSizeBytes: _minSizeMB * 1024 * 1024);
    if (mounted) {
      setState(() {
        _largeItems = items;
        _isScanningLarge = false;
      });
      _refreshVolume();
    }
  }

  int get _selectedDevBytes =>
      _devItems.where((i) => i.isSelected && i.isDeletable).fold(0, (sum, i) => sum + i.sizeBytes);

  int get _selectedAppsBytes =>
      _appItems.where((i) => i.isSelected && !i.isSystemApp).fold(0, (sum, i) => sum + i.sizeBytes);

  int get _selectedLargeBytes =>
      _largeItems.where((i) => i.isSelected).fold(0, (sum, i) => sum + i.sizeBytes);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Column(
        children: [
          _buildVolumeHeader(),
          const Divider(height: 1, color: AppTheme.darkBorder),
          _buildTabSwitcher(),
          const Divider(height: 1, color: AppTheme.darkBorder),
          Expanded(child: _buildCurrentTabContent()),
        ],
      ),
    );
  }

  Widget _buildVolumeHeader() {
    final pct = _volumeInfo.usagePercentage;
    final color = pct > 0.9 ? Colors.red : (pct > 0.8 ? Colors.orange : AppTheme.primaryAccent);

    return Container(
      padding: const EdgeInsets.all(16),
      color: AppTheme.darkSurface,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.storage_rounded, size: 28, color: color),
              const SizedBox(width: 12),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(_volumeInfo.driveName, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                  Text(
                    _service.isWindows ? 'Windows System Drive' : 'macOS Data Volume',
                    style: TextStyle(color: Colors.grey[400], fontSize: 12),
                  ),
                ],
              ),
              const Spacer(),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text('Free Space', style: TextStyle(color: Colors.grey[400], fontSize: 11)),
                  Text(
                    _volumeInfo.formattedFree,
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18, color: color),
                  ),
                ],
              ),
              const SizedBox(width: 24),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text('Total Capacity', style: TextStyle(color: Colors.grey[400], fontSize: 11)),
                  Text(_volumeInfo.formattedTotal, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15)),
                ],
              ),
            ],
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: pct.clamp(0.0, 1.0),
              minHeight: 10,
              backgroundColor: Colors.grey[800],
              valueColor: AlwaysStoppedAnimation<Color>(color),
            ),
          ),
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('${(pct * 100).toInt()}% used', style: TextStyle(color: Colors.grey[500], fontSize: 11)),
              Text('DevCleaner for ${_service.isWindows ? "Windows" : "Desktop"}', style: TextStyle(color: Colors.grey[500], fontSize: 11)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildTabSwitcher() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      color: AppTheme.darkBackground,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            for (final tab in AppTab.values)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: InkWell(
                  onTap: () {
                    setState(() => _currentTab = tab);
                    if (tab == AppTab.applications && _appItems.isEmpty) _scanApps();
                    if (tab == AppTab.largeStorage && _largeItems.isEmpty) _scanLargeStorage();
                  },
                  borderRadius: BorderRadius.circular(6),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    decoration: BoxDecoration(
                      color: _currentTab == tab ? AppTheme.primaryAccent : AppTheme.darkSurface,
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(
                        color: _currentTab == tab ? Colors.transparent : AppTheme.darkBorder,
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(tab.icon, size: 16, color: _currentTab == tab ? Colors.white : Colors.grey[300]),
                        const SizedBox(width: 8),
                        Text(
                          tab.title,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: _currentTab == tab ? Colors.white : Colors.grey[300],
                          ),
                        ),
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                          decoration: BoxDecoration(
                            color: _currentTab == tab ? Colors.white24 : Colors.grey[800],
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            _getTabCount(tab).toString(),
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                              color: _currentTab == tab ? Colors.white : Colors.grey[400],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  int _getTabCount(AppTab tab) {
    switch (tab) {
      case AppTab.devCaches: return _devItems.length;
      case AppTab.applications: return _appItems.length;
      case AppTab.largeStorage: return _largeItems.length;
    }
  }

  Widget _buildCurrentTabContent() {
    switch (_currentTab) {
      case AppTab.devCaches:
        return _buildDevCachesTab();
      case AppTab.applications:
        return _buildApplicationsTab();
      case AppTab.largeStorage:
        return _buildLargeStorageTab();
    }
  }

  // --- Tab 1: Dev Caches ---
  Widget _buildDevCachesTab() {
    final filtered = _devItems.where((i) {
      if (_devFilter == 'Safe') return i.tier == CleanTier.free || i.tier == CleanTier.cheap;
      if (_devFilter == 'Free') return i.tier == CleanTier.free;
      if (_devFilter == 'Cheap') return i.tier == CleanTier.cheap;
      if (_devFilter == 'Real Loss') return i.tier == CleanTier.realLoss;
      if (_devFilter == 'Protected') return i.tier == CleanTier.protected;
      return true;
    }).toList();

    return Column(
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          color: AppTheme.darkSurface.withValues(alpha: 0.5),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final f in ['All', 'Safe', 'Free', 'Cheap', 'Real Loss', 'Protected'])
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: FilterChip(
                      label: Text(f),
                      selected: _devFilter == f,
                      onSelected: (_) => setState(() => _devFilter = f),
                    ),
                  ),
                const SizedBox(width: 16),
                TextButton(
                  onPressed: () {
                    setState(() {
                      for (final i in _devItems) {
                        i.isSelected = (i.tier == CleanTier.free || i.tier == CleanTier.cheap);
                      }
                    });
                  },
                  child: const Text('Select Safe', style: TextStyle(color: Colors.green)),
                ),
                TextButton(
                  onPressed: () {
                    setState(() {
                      for (final i in _devItems) {
                        if (i.isDeletable) i.isSelected = true;
                      }
                    });
                  },
                  child: const Text('Select All'),
                ),
                TextButton(
                  onPressed: () {
                    setState(() {
                      for (final i in _devItems) {
                        i.isSelected = false;
                      }
                    });
                  },
                  child: const Text('Deselect', style: TextStyle(color: Colors.grey)),
                ),
              ],
            ),
          ),
        ),
        const Divider(height: 1, color: AppTheme.darkBorder),
        Expanded(
          child: _isScanningDev
              ? const Center(child: CircularProgressIndicator())
              : filtered.isEmpty
                  ? Center(child: Text('No cache items found', style: TextStyle(color: Colors.grey[500])))
                  : ListView.separated(
                      itemCount: filtered.length,
                      separatorBuilder: (_, _) => const Divider(height: 1, color: AppTheme.darkBorder),
                      itemBuilder: (context, idx) {
                        final item = filtered[idx];
                        return ListTile(
                          leading: item.isDeletable
                              ? Checkbox(
                                  value: item.isSelected,
                                  onChanged: (val) => setState(() => item.isSelected = val ?? false),
                                )
                              : const Icon(Icons.lock_rounded, size: 18, color: Colors.blue),
                          title: Row(
                            children: [
                              Text(item.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(
                                  color: Colors.grey[800],
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                child: Text(item.category, style: const TextStyle(fontSize: 10, color: Colors.grey)),
                              ),
                            ],
                          ),
                          subtitle: Text(
                            item.path,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(color: Colors.grey[400], fontSize: 11),
                          ),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                decoration: BoxDecoration(
                                  color: item.tier.color.withValues(alpha: 0.15),
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                child: Text(
                                  item.tier.label,
                                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: item.tier.color),
                                ),
                              ),
                              const SizedBox(width: 12),
                              SizedBox(
                                width: 80,
                                child: Text(
                                  item.formattedSize,
                                  textAlign: TextAlign.right,
                                  style: const TextStyle(fontWeight: FontWeight.bold),
                                ),
                              ),
                              IconButton(
                                icon: const Icon(Icons.open_in_new_rounded, size: 16),
                                onPressed: () => _service.openInFileManager(item.path),
                                tooltip: 'Open location',
                              ),
                            ],
                          ),
                        );
                      },
                    ),
        ),
        const Divider(height: 1, color: AppTheme.darkBorder),
        _buildFooter(
          selectedCount: _devItems.where((i) => i.isSelected).length,
          selectedSize: formatBytes(_selectedDevBytes),
          onScan: _scanDevCaches,
          onClean: _cleanSelectedDevItems,
          isScanning: _isScanningDev || _isCleaningDev,
          canClean: _selectedDevBytes > 0,
        ),
      ],
    );
  }

  Future<void> _cleanSelectedDevItems() async {
    final toClean = _devItems.where((i) => i.isSelected && i.isDeletable).toList();
    if (toClean.isEmpty) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Confirm Cache Clean'),
        content: Text('Are you sure you want to clean ${toClean.length} items (${formatBytes(_selectedDevBytes)})?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Clean Now'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      setState(() => _isCleaningDev = true);
      for (final item in toClean) {
        await _service.cleanItem(item);
      }
      setState(() => _isCleaningDev = false);
      _scanDevCaches();
    }
  }

  // --- Tab 2: Applications ---
  Widget _buildApplicationsTab() {
    final filtered = _appItems.where((a) {
      if (_appSearch.isEmpty) return true;
      return a.name.toLowerCase().contains(_appSearch.toLowerCase());
    }).toList();

    return Column(
      children: [
        Container(
          padding: const EdgeInsets.all(12),
          color: AppTheme.darkSurface.withValues(alpha: 0.5),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  decoration: InputDecoration(
                    hintText: 'Search installed applications...',
                    prefixIcon: const Icon(Icons.search, size: 18),
                    isDense: true,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                  onChanged: (val) => setState(() => _appSearch = val),
                ),
              ),
              const SizedBox(width: 12),
              OutlinedButton.icon(
                icon: const Icon(Icons.refresh_rounded, size: 16),
                label: const Text('Scan Apps'),
                onPressed: _scanApps,
              ),
            ],
          ),
        ),
        const Divider(height: 1, color: AppTheme.darkBorder),
        Expanded(
          child: _isScanningApps
              ? const Center(child: CircularProgressIndicator())
              : filtered.isEmpty
                  ? Center(child: Text('No applications found', style: TextStyle(color: Colors.grey[500])))
                  : ListView.separated(
                      itemCount: filtered.length,
                      separatorBuilder: (_, _) => const Divider(height: 1, color: AppTheme.darkBorder),
                      itemBuilder: (context, idx) {
                        final app = filtered[idx];
                        return ListTile(
                          leading: app.isSystemApp
                              ? const Icon(Icons.shield_rounded, size: 20, color: Colors.blue)
                              : Checkbox(
                                  value: app.isSelected,
                                  onChanged: (val) => setState(() => app.isSelected = val ?? false),
                                ),
                          title: Row(
                            children: [
                              Text(app.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                              if (app.isSystemApp) ...[
                                const SizedBox(width: 8),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                                  decoration: BoxDecoration(color: Colors.blue.withValues(alpha: 0.2), borderRadius: BorderRadius.circular(4)),
                                  child: const Text('System', style: TextStyle(fontSize: 10, color: Colors.blue)),
                                ),
                              ],
                            ],
                          ),
                          subtitle: Text(app.path, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: Colors.grey[400], fontSize: 11)),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(app.formattedSize, style: const TextStyle(fontWeight: FontWeight.bold)),
                              const SizedBox(width: 8),
                              IconButton(
                                icon: const Icon(Icons.open_in_new_rounded, size: 16),
                                onPressed: () => _service.openInFileManager(app.path),
                                tooltip: 'Open in Explorer',
                              ),
                            ],
                          ),
                        );
                      },
                    ),
        ),
        const Divider(height: 1, color: AppTheme.darkBorder),
        _buildFooter(
          selectedCount: _appItems.where((a) => a.isSelected).length,
          selectedSize: formatBytes(_selectedAppsBytes),
          onScan: _scanApps,
          onClean: _deleteSelectedApps,
          isScanning: _isScanningApps,
          canClean: _selectedAppsBytes > 0,
        ),
      ],
    );
  }

  Future<void> _deleteSelectedApps() async {
    final toDelete = _appItems.where((a) => a.isSelected && !a.isSystemApp).toList();
    if (toDelete.isEmpty) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Confirm App Deletion'),
        content: Text('Are you sure you want to delete ${toDelete.length} applications (${formatBytes(_selectedAppsBytes)})?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      for (final app in toDelete) {
        await _service.deleteStorageItem(app.path);
      }
      _scanApps();
    }
  }

  // --- Tab 3: Large Folders & Files ---
  Widget _buildLargeStorageTab() {
    final filtered = _largeItems.where((i) {
      if (_largeCategoryFilter == 'Folders') return i.isDirectory;
      if (_largeCategoryFilter == 'Files') return !i.isDirectory;
      return true;
    }).toList();

    return Column(
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          color: AppTheme.darkSurface.withValues(alpha: 0.5),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final f in ['All', 'Folders', 'Files'])
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: FilterChip(
                      label: Text(f),
                      selected: _largeCategoryFilter == f,
                      onSelected: (_) => setState(() => _largeCategoryFilter = f),
                    ),
                  ),
                const SizedBox(width: 16),
                const Text('Min size:', style: TextStyle(fontSize: 12, color: Colors.grey)),
                const SizedBox(width: 8),
                DropdownButton<int>(
                  value: _minSizeMB,
                  isDense: true,
                  items: const [
                    DropdownMenuItem(value: 100, child: Text('100 MB')),
                    DropdownMenuItem(value: 300, child: Text('300 MB')),
                    DropdownMenuItem(value: 500, child: Text('500 MB')),
                    DropdownMenuItem(value: 1000, child: Text('1 GB')),
                    DropdownMenuItem(value: 2000, child: Text('2 GB')),
                  ],
                  onChanged: (val) {
                    if (val != null) {
                      setState(() => _minSizeMB = val);
                      _scanLargeStorage();
                    }
                  },
                ),
                const SizedBox(width: 16),
                OutlinedButton.icon(
                  icon: const Icon(Icons.refresh_rounded, size: 16),
                  label: const Text('Scan Items'),
                  onPressed: _scanLargeStorage,
                ),
              ],
            ),
          ),
        ),
        const Divider(height: 1, color: AppTheme.darkBorder),
        Expanded(
          child: _isScanningLarge
              ? const Center(child: CircularProgressIndicator())
              : filtered.isEmpty
                  ? Center(child: Text('No large items found (> $_minSizeMB MB)', style: TextStyle(color: Colors.grey[500])))
                  : ListView.separated(
                      itemCount: filtered.length,
                      separatorBuilder: (_, _) => const Divider(height: 1, color: AppTheme.darkBorder),
                      itemBuilder: (context, idx) {
                        final item = filtered[idx];
                        return ListTile(
                          leading: Checkbox(
                            value: item.isSelected,
                            onChanged: (val) => setState(() => item.isSelected = val ?? false),
                          ),
                          title: Row(
                            children: [
                              Icon(item.icon, size: 18, color: item.isDirectory ? Colors.blue : Colors.purpleAccent),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(item.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600)),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                                decoration: BoxDecoration(color: Colors.grey[800], borderRadius: BorderRadius.circular(4)),
                                child: Text(item.kind, style: const TextStyle(fontSize: 10, color: Colors.grey)),
                              ),
                            ],
                          ),
                          subtitle: Text(item.path, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: Colors.grey[400], fontSize: 11)),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(item.formattedSize, style: const TextStyle(fontWeight: FontWeight.bold)),
                              const SizedBox(width: 8),
                              IconButton(
                                icon: const Icon(Icons.open_in_new_rounded, size: 16),
                                onPressed: () => _service.openInFileManager(item.path),
                                tooltip: 'Open in Explorer',
                              ),
                            ],
                          ),
                        );
                      },
                    ),
        ),
        const Divider(height: 1, color: AppTheme.darkBorder),
        _buildFooter(
          selectedCount: _largeItems.where((i) => i.isSelected).length,
          selectedSize: formatBytes(_selectedLargeBytes),
          onScan: _scanLargeStorage,
          onClean: _deleteSelectedLargeItems,
          isScanning: _isScanningLarge,
          canClean: _selectedLargeBytes > 0,
        ),
      ],
    );
  }

  Future<void> _deleteSelectedLargeItems() async {
    final toDelete = _largeItems.where((i) => i.isSelected).toList();
    if (toDelete.isEmpty) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Confirm Deletion'),
        content: Text('Are you sure you want to delete ${toDelete.length} large items (${formatBytes(_selectedLargeBytes)})?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      for (final item in toDelete) {
        await _service.deleteStorageItem(item.path);
      }
      _scanLargeStorage();
    }
  }

  Widget _buildFooter({
    required int selectedCount,
    required String selectedSize,
    required VoidCallback onScan,
    required VoidCallback onClean,
    required bool isScanning,
    required bool canClean,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      color: AppTheme.darkSurface,
      child: Row(
        children: [
          Text(
            selectedCount > 0 ? 'Selected $selectedCount items ($selectedSize)' : 'Select items to clean',
            style: TextStyle(color: Colors.grey[400], fontSize: 13),
          ),
          const Spacer(),
          OutlinedButton.icon(
            icon: const Icon(Icons.refresh_rounded, size: 16),
            label: const Text('Rescan'),
            onPressed: isScanning ? null : onScan,
          ),
          const SizedBox(width: 12),
          FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: Colors.redAccent),
            icon: const Icon(Icons.delete_rounded, size: 16),
            label: Text(selectedCount > 0 ? 'Clean Selected ($selectedSize)' : 'Clean Selected'),
            onPressed: (!isScanning && canClean) ? onClean : null,
          ),
        ],
      ),
    );
  }
}
