import 'dart:io';
import 'package:cave_pos/app/router.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:cave_pos/core/providers/providers.dart';
import 'package:cave_pos/core/l10n/app_localizations.dart';
import 'package:cave_pos/core/services/backup_service.dart';
import 'package:file_picker/file_picker.dart';
import 'package:path/path.dart' as p;
import 'settings_shared.dart';

class BackupTab extends ConsumerStatefulWidget {
  const BackupTab({super.key});

  @override
  ConsumerState<BackupTab> createState() => _BackupTabState();
}

class _BackupTabState extends ConsumerState<BackupTab> {
  List<FileSystemEntity> _backups = [];
  bool _loading = true;
  bool _working = false;
  BackupProgress? _progress;
  BackupCancellation? _cancellation;
  String? _lastVerified;
  void _onProgress(BackupProgress value) {
    if (mounted) setState(() => _progress = value);
  }

  String? _lastAutoBackupDate;
  BackupSettings _backupSettings = const BackupSettings();

  String _todayKey() {
    final now = DateTime.now();
    return '${now.year.toString().padLeft(4, '0')}-'
        '${now.month.toString().padLeft(2, '0')}-'
        '${now.day.toString().padLeft(2, '0')}';
  }

  @override
  void initState() {
    super.initState();
    _loadBackups();
  }

  TimeOfDay _timeFromStoredValue(String value) {
    final parts = value.split(':');
    if (parts.length != 2) return const TimeOfDay(hour: 2, minute: 0);
    final hour = int.tryParse(parts[0]);
    final minute = int.tryParse(parts[1]);
    if (hour == null || minute == null) {
      return const TimeOfDay(hour: 2, minute: 0);
    }
    return TimeOfDay(
      hour: hour.clamp(0, 23).toInt(),
      minute: minute.clamp(0, 59).toInt(),
    );
  }

  String _timeToStoredValue(TimeOfDay time) {
    return '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';
  }

  Future<void> _saveBackupSettings(BackupSettings settings) async {
    await ref
        .read(backupServiceProvider)
        .saveSettings(ref.read(preferencesServiceProvider), settings);
    if (mounted) {
      setState(() => _backupSettings = settings);
    }
    await _loadBackups();
  }

  Future<void> _pickBackupDestination() async {
    final selectedPath = await FilePicker.platform.getDirectoryPath();
    if (selectedPath == null) return;
    await _saveBackupSettings(
      BackupSettings(
        autoBackupEnabled: _backupSettings.autoBackupEnabled,
        autoBackupTime: _backupSettings.autoBackupTime,
        backupDestinationPath: selectedPath,
        autoBackupRetentionDays: _backupSettings.autoBackupRetentionDays,
      ),
    );
  }

  Future<void> _clearBackupDestination() async {
    await _saveBackupSettings(
      BackupSettings(
        autoBackupEnabled: _backupSettings.autoBackupEnabled,
        autoBackupTime: _backupSettings.autoBackupTime,
        backupDestinationPath: null,
        autoBackupRetentionDays: _backupSettings.autoBackupRetentionDays,
      ),
    );
  }

  Future<void> _loadBackups() async {
    try {
      final backupService = ref.read(backupServiceProvider);
      final prefs = ref.read(preferencesServiceProvider);
      await backupService.ensureScheduledAutoBackup(prefs);

      final settings = await backupService.loadSettings(prefs);

      final lastAuto = await prefs.getString(
        BackupService.lastAutoBackupDateKey,
      );
      final lastVerified = await prefs.getString(
        BackupService.lastVerifiedBackupAtKey,
      );
      final backups = await backupService.listBackups(
        destinationPath: settings.backupDestinationPath,
      );
      if (mounted) {
        setState(() {
          _lastVerified = lastVerified;
          _lastAutoBackupDate = lastAuto;
          _backupSettings = settings;
          _backups = backups;
          _loading = false;
        });
      }
    } catch (e, st) {
      debugPrint('[Settings][Backup] Failed to load backups: $e');
      debugPrint(st.toString());
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  Future<void> _previewBackupDb() async {
    final t = AppLocalizations.of(context);
    String? path;
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['db', 'zip'],
      );
      if (result == null || result.files.first.path == null) return;
      path = result.files.first.path!;
    } catch (e, st) {
      debugPrint('[Settings][Backup] DB picker failed: $e');
      debugPrint(st.toString());
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(t.tr('backupDbPickFailed'))));
      }
      path = await _promptDbPath(t);
      if (path == null || path.isEmpty) return;
    }
    setState(() => _working = true);
    try {
      final preview = await ref
          .read(backupServiceProvider)
          .previewDatabase(path);
      if (!mounted) return;

      final entries =
          preview.tableCounts.entries.toList()
            ..sort((a, b) => a.key.compareTo(b.key));

      await showDialog(
        context: context,
        builder:
            (ctx) => AlertDialog(
              title: Text(t.tr('backupDbPreviewTitle')),
              content: SizedBox(
                width: 420,
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(p.basename(preview.path)),
                      const SizedBox(height: 12),
                      Text(
                        t.tr('backupDbPreviewTables'),
                        style: Theme.of(ctx).textTheme.titleSmall,
                      ),
                      const SizedBox(height: 6),
                      ...entries.map(
                        (e) => Padding(
                          padding: const EdgeInsets.only(bottom: 4),
                          child: Row(
                            children: [
                              Expanded(child: Text(e.key)),
                              Text(e.value.toString()),
                            ],
                          ),
                        ),
                      ),
                      if (preview.missingTables.isNotEmpty) ...[
                        const SizedBox(height: 12),
                        Text(
                          t.tr('backupDbPreviewMissing'),
                          style: Theme.of(ctx).textTheme.titleSmall,
                        ),
                        const SizedBox(height: 6),
                        Text(preview.missingTables.join(', ')),
                      ],
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: Text(t.tr('close')),
                ),
              ],
            ),
      );
    } catch (e, st) {
      debugPrint('[Settings][Backup] DB preview failed for "$path": $e');
      debugPrint(st.toString());
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('${t.tr('backupDbPreviewFailed')} (${e.toString()})'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  Future<String?> _promptDbPath(AppLocalizations t) async {
    final ctrl = TextEditingController();
    final result = await showDialog<String?>(
      context: context,
      builder:
          (ctx) => AlertDialog(
            title: Text(t.tr('backupDbPathTitle')),
            content: TextField(
              controller: ctrl,
              decoration: InputDecoration(
                labelText: t.tr('backupDbPathLabel'),
                hintText: t.tr('backupDbPathHint'),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: Text(t.tr('cancel')),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
                child: Text(t.tr('previewDb')),
              ),
            ],
          ),
    );
    return result?.trim();
  }

  Future<void> _createBackup() async {
    setState(() {
      _working = true;
      _progress = const BackupProgress('preparing');
    });
    _cancellation = BackupCancellation();
    final t = AppLocalizations.of(context);
    try {
      final path = await ref
          .read(backupServiceProvider)
          .createBackup(
            destinationPath: _backupSettings.backupDestinationPath,
            onProgress: _onProgress,
            cancellation: _cancellation,
          );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('${t.tr('backupCreated')}: $path')),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              t.tr(
                error is BackupCancelled ? 'backupCancelled' : 'backupFailed',
              ),
            ),
          ),
        );
      }
    } finally {
      _cancellation = null;
      if (mounted) {
        setState(() {
          _working = false;
          _progress = null;
        });
        await _loadBackups();
      }
    }
  }

  Future<void> _restoreBackup(String path) async {
    final t = AppLocalizations.of(context);
    final confirm = await showDialog<bool>(
      context: context,
      builder:
          (ctx) => AlertDialog(
            title: Text(t.tr('restoreBackup')),
            content: Text(t.tr('restoreWarning')),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: Text(t.tr('cancel')),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: Text(t.tr('restore')),
              ),
            ],
          ),
    );
    if (confirm != true) return;

    setState(() => _working = true);
    String message;
    try {
      await ref
          .read(backupServiceProvider)
          .restoreBackup(path, onProgress: _onProgress);
      // A restored identity must sign in again; discard rows and permissions from the replaced database.
      ref.invalidate(productListProvider);
      ref.invalidate(categoryListProvider);
      ref.invalidate(brandListProvider);
      ref.invalidate(customerListProvider);
      ref.invalidate(currencyListProvider);
      ref.invalidate(orderListProvider);
      ref.invalidate(shopProfileProvider);
      ref.invalidate(posLicenseProvider);
      ref.invalidate(licenseStatusProvider);
      ref.invalidate(localCapacityProvider);
      ref.invalidate(localSignInModeProvider);
      ref.invalidate(authBypassEnabledProvider);
      ref.invalidate(showPremiumFeaturesProvider);
      ref.invalidate(ownerRecoveryKeyProvider);
      ref.invalidate(cloudSyncServiceProvider);
      ref.invalidate(cloudSyncLinkedEmailProvider);
      ref.invalidate(cloudSyncLinkedShopIdProvider);
      ref.invalidate(cloudSyncLinkedShopNameProvider);
      ref.invalidate(cloudSyncEnabledProvider);
      ref.invalidate(cloudCapacityProvider);
      ref.read(cartProvider.notifier).clear();
      ref.read(activeTableProvider.notifier).state = null;
      ref.read(includeArchivedOrdersProvider.notifier).state = false;
      ref.invalidate(restaurantModeProvider);
      ref.invalidate(restaurantPlanProvider);
      ref.invalidate(dueOrdersProvider);
      ref.invalidate(allOrderCountProvider);
      ref.read(currentUserProvider.notifier).state = null;
      if (mounted) {
        Navigator.of(
          context,
        ).pushNamedAndRemoveUntil(Routes.login, (_) => false);
      }
      message = t.tr('backupRestored');
    } catch (e) {
      message = t.tr('restoreFailed').replaceAll('{error}', '$e');
    }
    if (!mounted) return;
    setState(() {
      _working = false;
      _progress = null;
    });
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
    await _loadBackups();
  }

  Future<void> _importBackup() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['zip', 'db'],
    );
    if (result != null && result.files.first.path != null) {
      await _restoreBackup(result.files.first.path!);
    }
  }

  @override
  Widget build(BuildContext context) {
    final storageHealth = ref.watch(localStorageHealthProvider).valueOrNull;
    final t = AppLocalizations.of(context);
    final todayDone = _lastAutoBackupDate == _todayKey();
    final cs = Theme.of(context).colorScheme;
    final backupTime = _timeFromStoredValue(_backupSettings.autoBackupTime);

    return SingleChildScrollView(
      padding: kSettingsPagePadding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (_progress != null)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    LinearProgressIndicator(value: _progress!.fraction),
                    const SizedBox(height: 8),
                    Text(t.tr('backupStage_${_progress!.stage}')),
                    if (_cancellation != null)
                      TextButton(
                        onPressed: () => _cancellation?.cancel(),
                        child: Text(t.tr('cancel')),
                      ),
                  ],
                ),
              ),
            ),
          if (_lastVerified != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: Text('${t.tr('backupLastVerified')}: $_lastVerified'),
            ),
          if (storageHealth != null)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      t.tr('localStorageTitle'),
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      t
                          .tr('localRecordCounts')
                          .replaceAll('{products}', '${storageHealth.products}')
                          .replaceAll(
                            '{customers}',
                            '${storageHealth.customers}',
                          )
                          .replaceAll('{orders}', '${storageHealth.orders}'),
                    ),
                    Text(
                      t
                          .tr('localStorageSize')
                          .replaceAll(
                            '{size}',
                            ((storageHealth.databaseBytes +
                                        storageHealth.imageBytes) /
                                    1048576)
                                .toStringAsFixed(1),
                          ),
                    ),
                    if (storageHealth.freeBytes != null)
                      Text(
                        t
                            .tr('localDiskFree')
                            .replaceAll(
                              '{size}',
                              (storageHealth.freeBytes! / 1073741824)
                                  .toStringAsFixed(1),
                            ),
                      ),
                    if (storageHealth.lowSpace)
                      Text(
                        t.tr('localDiskLow'),
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                  ],
                ),
              ),
            ),
          SettingsSectionCard(
            title: t.tr('autoBackupEnabled'),
            subtitle: t.tr('autoBackupEnabledDesc'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(t.tr('autoBackupEnabled')),
                  subtitle: Text(t.tr('autoBackupEnabledDesc')),
                  value: _backupSettings.autoBackupEnabled,
                  onChanged:
                      _working
                          ? null
                          : (v) => _saveBackupSettings(
                            BackupSettings(
                              autoBackupEnabled: v,
                              autoBackupTime: _backupSettings.autoBackupTime,
                              backupDestinationPath:
                                  _backupSettings.backupDestinationPath,
                              autoBackupRetentionDays:
                                  _backupSettings.autoBackupRetentionDays,
                            ),
                          ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(t.tr('autoBackupTime')),
                        subtitle: Text(
                          MaterialLocalizations.of(
                            context,
                          ).formatTimeOfDay(backupTime),
                        ),
                      ),
                    ),
                    OutlinedButton(
                      onPressed:
                          !_backupSettings.autoBackupEnabled || _working
                              ? null
                              : () async {
                                final picked = await showTimePicker(
                                  context: context,
                                  initialTime: backupTime,
                                );
                                if (picked == null) return;
                                await _saveBackupSettings(
                                  BackupSettings(
                                    autoBackupEnabled:
                                        _backupSettings.autoBackupEnabled,
                                    autoBackupTime: _timeToStoredValue(picked),
                                    backupDestinationPath:
                                        _backupSettings.backupDestinationPath,
                                    autoBackupRetentionDays:
                                        _backupSettings.autoBackupRetentionDays,
                                  ),
                                );
                              },
                      child: Text(t.tr('change')),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  t.tr('backupDestination'),
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                const SizedBox(height: 6),
                Text(
                  _backupSettings.backupDestinationPath ??
                      t.tr('backupDestinationDefault'),
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    OutlinedButton.icon(
                      onPressed: _working ? null : _pickBackupDestination,
                      icon: const Icon(Icons.folder_open),
                      label: Text(t.tr('chooseFolder')),
                    ),
                    OutlinedButton(
                      onPressed:
                          _working ||
                                  _backupSettings.backupDestinationPath == null
                              ? null
                              : _clearBackupDestination,
                      child: Text(t.tr('useDefaultLocation')),
                    ),
                  ],
                ),
              ],
            ),
          ),
          kSettingsSectionGap,
          Card(
            color: cs.secondaryContainer.withValues(alpha: 0.45),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.shield_outlined, color: cs.primary),
                      const SizedBox(width: 8),
                      Text(
                        t.tr('backupHintTitle'),
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(t.tr('backupHintBody')),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Icon(
                        todayDone ? Icons.check_circle : Icons.info_outline,
                        size: 18,
                        color: todayDone ? Colors.green : cs.primary,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          todayDone
                              ? t.tr('backupTodayDone')
                              : t.tr('backupTodayPending'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${t.tr('backupLastAutoDate')}: ${_lastAutoBackupDate ?? t.tr('backupNever')}',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          ),
          kSettingsSectionGap,
          SettingsSectionCard(
            child: Wrap(
              spacing: 12,
              runSpacing: 12,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                FilledButton.icon(
                  onPressed: _working ? null : _createBackup,
                  icon: const Icon(Icons.backup),
                  label: Text(t.tr('createBackup')),
                ),
                OutlinedButton.icon(
                  onPressed: _working ? null : _importBackup,
                  icon: const Icon(Icons.upload_file),
                  label: Text(t.tr('importBackup')),
                ),
                OutlinedButton.icon(
                  onPressed: _working ? null : _previewBackupDb,
                  icon: const Icon(Icons.visibility_outlined),
                  label: Text(t.tr('previewDb')),
                ),
                if (_working)
                  const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          SettingsSectionCard(
            title: t.tr('availableBackups'),
            child:
                _loading
                    ? const CircularProgressIndicator()
                    : _backups.isEmpty
                    ? Text(t.tr('noBackups'))
                    : Column(
                      children:
                          _backups.map((b) {
                            final name = p.basename(b.path);
                            final isAuto = name.endsWith('.db');
                            return Card(
                              margin: const EdgeInsets.only(bottom: 8),
                              child: ListTile(
                                leading: Icon(
                                  isAuto ? Icons.schedule : Icons.archive,
                                ),
                                title: Text(name),
                                subtitle: Text(
                                  t.tr(
                                    isAuto
                                        ? 'backupKindAuto'
                                        : 'backupKindManual',
                                  ),
                                ),
                                trailing: TextButton(
                                  onPressed: () => _restoreBackup(b.path),
                                  child: Text(t.tr('restore')),
                                ),
                              ),
                            );
                          }).toList(),
                    ),
          ),
        ],
      ),
    );
  }
}
