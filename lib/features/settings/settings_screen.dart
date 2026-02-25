import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:cave_pos/app/router.dart';
import 'package:cave_pos/core/models/entities.dart';
import 'package:cave_pos/core/providers/providers.dart';
import 'package:cave_pos/core/l10n/app_localizations.dart';
import 'package:cave_pos/core/services/backup_service.dart';
import 'package:cave_pos/core/services/receipt_settings_service.dart';
import 'package:cave_pos/core/services/update_service.dart';
import 'package:cave_pos/features/auth/user_management_screen.dart';
import 'package:cave_pos/features/shared/app_shell.dart';
import 'package:cave_pos/features/shared/responsive_page_header.dart';
import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:window_manager/window_manager.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:printing/printing.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabCtrl;

  @override
  void initState() {
    super.initState();
    _tabCtrl = TabController(length: 10, vsync: this);
  }

  @override
  void dispose() {
    _tabCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return AppShell(
      currentRoute: Routes.settings,
      body: Column(
        children: [
          ResponsivePageHeader(title: t.tr('settings')),
          TabBar(
            controller: _tabCtrl,
            isScrollable: true,
            tabs: [
              Tab(text: t.tr('shopBranding')),
              Tab(text: t.tr('currencies')),
              Tab(text: t.tr('usersAndRoles')),
              Tab(text: t.tr('backupRestore')),
              Tab(text: t.tr('language')),
              Tab(text: t.tr('appearance')),
              Tab(text: t.tr('fontSettings')),
              Tab(text: t.tr('receiptCustomization')),
              Tab(text: t.tr('others')),
              Tab(text: t.tr('hardwareSetup')),
            ],
          ),
          Expanded(
            child: TabBarView(
              controller: _tabCtrl,
              children: const [
                _BrandingTab(),
                _CurrencyTab(),
                UserManagementScreen(),
                _BackupTab(),
                _LanguageTab(),
                _AppearanceTab(),
                _FontSettingsTab(),
                _ReceiptCustomizationTab(),
                _OthersTab(),
                _HardwareTab(),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

const _kSettingsPagePadding = EdgeInsets.all(24);
const _kSettingsSectionGap = SizedBox(height: 16);

class _SettingsSectionCard extends StatelessWidget {
  const _SettingsSectionCard({required this.child, this.title, this.subtitle});

  final Widget child;
  final String? title;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (title != null) ...[
              Text(
                title!,
                style: Theme.of(
                  context,
                ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
              ),
              if (subtitle != null) ...[
                const SizedBox(height: 4),
                Text(subtitle!, style: Theme.of(context).textTheme.bodySmall),
              ],
              const SizedBox(height: 12),
            ],
            child,
          ],
        ),
      ),
    );
  }
}

// ── Branding Tab ──────────────────────────────

class _BrandingTab extends ConsumerStatefulWidget {
  const _BrandingTab();

  @override
  ConsumerState<_BrandingTab> createState() => _BrandingTabState();
}

class _BrandingTabState extends ConsumerState<_BrandingTab> {
  final _nameCtrl = TextEditingController();
  final _addressCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _taxIdCtrl = TextEditingController();
  String _baseCurrency = 'USD';
  String? _receiptFooter;
  String? _logoPath;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final profile = await ref.read(shopServiceProvider).getProfile();
    _nameCtrl.text = profile.name;
    _addressCtrl.text = profile.address ?? '';
    _phoneCtrl.text = profile.phone ?? '';
    _taxIdCtrl.text = profile.taxId ?? '';
    _receiptFooter = profile.receiptFooter;
    _baseCurrency = profile.baseCurrency;
    _logoPath = _isValidLogoPath(profile.logoPath) ? profile.logoPath : null;
    if (mounted) setState(() => _loading = false);
  }

  bool _isValidLogoPath(String? logoPath) {
    if (logoPath == null || logoPath.isEmpty) return false;
    if (logoPath.startsWith('assets/')) return true;
    return _isReadableFile(logoPath);
  }

  bool _isReadableFile(String filePath) {
    try {
      final file = File(filePath);
      if (!file.existsSync()) return false;
      final handle = file.openSync(mode: FileMode.read);
      handle.closeSync();
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<String?> _persistLogoFile(String sourcePath) async {
    try {
      final source = File(sourcePath);
      if (!source.existsSync()) return null;
      final appDir = await getApplicationSupportDirectory();
      final logosDir = Directory(p.join(appDir.path, 'logos'));
      if (!logosDir.existsSync()) {
        logosDir.createSync(recursive: true);
      }
      final ext = p.extension(sourcePath).toLowerCase();
      final target = p.join(
        logosDir.path,
        'shop_logo_${DateTime.now().millisecondsSinceEpoch}$ext',
      );
      await source.copy(target);
      return target;
    } catch (_) {
      return null;
    }
  }

  Future<void> _pickLogo() async {
    final result = await FilePicker.platform.pickFiles(type: FileType.image);
    if (result != null &&
        result.files.isNotEmpty &&
        result.files.first.path != null) {
      final storedPath = await _persistLogoFile(result.files.first.path!);
      if (storedPath != null) {
        setState(() => _logoPath = storedPath);
      }
    }
  }

  Future<void> _save() async {
    final profile = ShopProfile(
      name: _nameCtrl.text.trim(),
      address:
          _addressCtrl.text.trim().isEmpty ? null : _addressCtrl.text.trim(),
      phone: _phoneCtrl.text.trim().isEmpty ? null : _phoneCtrl.text.trim(),
      taxId: _taxIdCtrl.text.trim().isEmpty ? null : _taxIdCtrl.text.trim(),
      logoPath: _logoPath,
      receiptFooter: _receiptFooter,
      baseCurrency: _baseCurrency,
    );
    await ref.read(shopServiceProvider).updateProfile(profile);
    ref.invalidate(shopProfileProvider);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppLocalizations.of(context).tr('shopProfileSaved')),
        ),
      );
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _addressCtrl.dispose();
    _phoneCtrl.dispose();
    _taxIdCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());

    final t = AppLocalizations.of(context);

    return SingleChildScrollView(
      padding: _kSettingsPagePadding,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 500),
          child: Column(
            children: [
              _SettingsSectionCard(
                title: t.tr('uploadLogo'),
                child: Center(
                  child: Column(
                    children: [
                      GestureDetector(
                        onTap: _pickLogo,
                        child: Container(
                          width: 120,
                          height: 120,
                          decoration: BoxDecoration(
                            border: Border.all(color: Colors.grey.shade300),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child:
                              _logoPath != null
                                  ? ClipRRect(
                                    borderRadius: BorderRadius.circular(12),
                                    child:
                                        _logoPath!.startsWith('assets/')
                                            ? Image.asset(
                                              _logoPath!,
                                              fit: BoxFit.cover,
                                              errorBuilder:
                                                  (_, __, ___) => const Icon(
                                                    Icons.store,
                                                    size: 48,
                                                  ),
                                            )
                                            : _isReadableFile(_logoPath!)
                                            ? Image.file(
                                              File(_logoPath!),
                                              fit: BoxFit.cover,
                                              errorBuilder:
                                                  (_, __, ___) => const Icon(
                                                    Icons.store,
                                                    size: 48,
                                                  ),
                                            )
                                            : const Icon(Icons.store, size: 48),
                                  )
                                  : const Icon(
                                    Icons.store,
                                    size: 48,
                                    color: Colors.grey,
                                  ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      TextButton(
                        onPressed: _pickLogo,
                        child: Text(t.tr('uploadLogo')),
                      ),
                    ],
                  ),
                ),
              ),
              _kSettingsSectionGap,
              _SettingsSectionCard(
                child: Column(
                  children: [
                    TextField(
                      controller: _nameCtrl,
                      decoration: InputDecoration(labelText: t.tr('shopName')),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _addressCtrl,
                      decoration: InputDecoration(labelText: t.tr('address')),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _phoneCtrl,
                      decoration: InputDecoration(labelText: t.tr('phone')),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _taxIdCtrl,
                      decoration: InputDecoration(labelText: t.tr('taxId')),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: FilledButton(
                  onPressed: _save,
                  child: Text(t.tr('saveShopProfile')),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ── Currency Tab ──────────────────────────────

class _CurrencyTab extends ConsumerStatefulWidget {
  const _CurrencyTab();

  @override
  ConsumerState<_CurrencyTab> createState() => _CurrencyTabState();
}

class _CurrencyTabState extends ConsumerState<_CurrencyTab> {
  void _showAddDialog() {
    final codeCtrl = TextEditingController();
    final nameCtrl = TextEditingController();
    final symbolCtrl = TextEditingController();
    final rateCtrl = TextEditingController(text: '1.0');
    final t = AppLocalizations.of(context);

    showDialog(
      context: context,
      builder:
          (ctx) => AlertDialog(
            title: Text(t.tr('addCurrency')),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: codeCtrl,
                  decoration: InputDecoration(labelText: t.tr('currencyCode')),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: nameCtrl,
                  decoration: InputDecoration(labelText: t.tr('currencyName')),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: symbolCtrl,
                  decoration: InputDecoration(
                    labelText: t.tr('currencySymbol'),
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: rateCtrl,
                  decoration: InputDecoration(labelText: t.tr('rateToBase')),
                  keyboardType: TextInputType.number,
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: Text(t.tr('cancel')),
              ),
              FilledButton(
                onPressed: () async {
                  final c = CurrencyEntity(
                    code: codeCtrl.text.trim().toUpperCase(),
                    name: nameCtrl.text.trim(),
                    symbol: symbolCtrl.text.trim(),
                    rateToBase: double.tryParse(rateCtrl.text) ?? 1.0,
                  );
                  await ref.read(currencyServiceProvider).upsert(c);
                  ref.invalidate(currencyListProvider);
                  if (ctx.mounted) Navigator.pop(ctx);
                },
                child: Text(t.tr('save')),
              ),
            ],
          ),
    );
  }

  void _showEditDialog(CurrencyEntity currency) {
    final nameCtrl = TextEditingController(text: currency.name);
    final symbolCtrl = TextEditingController(text: currency.symbol);
    final rateCtrl = TextEditingController(
      text: currency.rateToBase.toString(),
    );
    final t = AppLocalizations.of(context);

    showDialog(
      context: context,
      builder:
          (ctx) => AlertDialog(
            title: Text(t.tr('editCurrency')),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  readOnly: true,
                  controller: TextEditingController(text: currency.code),
                  decoration: InputDecoration(labelText: t.tr('currencyCode')),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: nameCtrl,
                  decoration: InputDecoration(labelText: t.tr('currencyName')),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: symbolCtrl,
                  decoration: InputDecoration(
                    labelText: t.tr('currencySymbol'),
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: rateCtrl,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(labelText: t.tr('rateToBase')),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: Text(t.tr('cancel')),
              ),
              FilledButton(
                onPressed: () async {
                  final updated = CurrencyEntity(
                    code: currency.code,
                    name: nameCtrl.text.trim(),
                    symbol: symbolCtrl.text.trim(),
                    rateToBase: double.tryParse(rateCtrl.text) ?? 1.0,
                  );
                  await ref.read(currencyServiceProvider).upsert(updated);
                  ref.invalidate(currencyListProvider);
                  if (ctx.mounted) Navigator.pop(ctx);
                },
                child: Text(t.tr('save')),
              ),
            ],
          ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final currenciesAsync = ref.watch(currencyListProvider);
    final shopAsync = ref.watch(shopProfileProvider);
    final t = AppLocalizations.of(context);

    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        heroTag: null,
        onPressed: _showAddDialog,
        icon: const Icon(Icons.add),
        label: Text(t.tr('addCurrency')),
      ),
      body: currenciesAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('${t.tr('error')}: $e')),
        data: (currencies) {
          if (currencies.isEmpty) {
            return Center(child: Text(t.tr('noCurrencies')));
          }
          final baseCurrency = shopAsync.valueOrNull?.baseCurrency ?? 'USD';

          return ListView(
            padding: _kSettingsPagePadding,
            children: [
              _SettingsSectionCard(
                title: t.tr('baseCurrency'),
                child: DropdownButtonFormField<String>(
                  initialValue: baseCurrency,
                  decoration: InputDecoration(labelText: t.tr('baseCurrency')),
                  items:
                      currencies
                          .map(
                            (c) => DropdownMenuItem(
                              value: c.code,
                              child: Text('${c.code} (${c.symbol})'),
                            ),
                          )
                          .toList(),
                  onChanged: (v) async {
                    if (v == null || v == baseCurrency) return;
                    final currentProfile =
                        await ref.read(shopServiceProvider).getProfile();
                    await ref
                        .read(shopServiceProvider)
                        .updateProfile(
                          currentProfile.copyWith(baseCurrency: v),
                        );
                    ref.invalidate(shopProfileProvider);
                    ref.invalidate(posDisplayCurrencyProvider);
                  },
                ),
              ),
              _kSettingsSectionGap,
              ...currencies.map((c) {
                return Card(
                  child: ListTile(
                    leading: CircleAvatar(child: Text(c.symbol)),
                    title: Text('${c.code} – ${c.name}'),
                    subtitle: Text(
                      '${t.tr('rateToBaseLabel')}: ${c.rateToBase}',
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          icon: const Icon(Icons.edit),
                          tooltip: t.tr('edit'),
                          onPressed: () => _showEditDialog(c),
                        ),
                        IconButton(
                          icon: const Icon(Icons.delete),
                          onPressed: () async {
                            await ref
                                .read(currencyServiceProvider)
                                .delete(c.code);
                            ref.invalidate(currencyListProvider);
                          },
                        ),
                      ],
                    ),
                  ),
                );
              }),
            ],
          );
        },
      ),
    );
  }
}

// ── Backup Tab ────────────────────────────────

class _BackupTab extends ConsumerStatefulWidget {
  const _BackupTab();

  @override
  ConsumerState<_BackupTab> createState() => _BackupTabState();
}

class _BackupTabState extends ConsumerState<_BackupTab> {
  List<FileSystemEntity> _backups = [];
  bool _loading = true;
  bool _working = false;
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

      final lastAuto = await ref
          .read(preferencesServiceProvider)
          .getString(BackupService.lastAutoBackupDateKey);
      final backups = await backupService.listBackups(
        destinationPath: settings.backupDestinationPath,
      );
      if (mounted) {
        setState(() {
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
    setState(() => _working = true);
    final path = await ref
        .read(backupServiceProvider)
        .createBackup(destinationPath: _backupSettings.backupDestinationPath);
    await _loadBackups();
    setState(() => _working = false);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '${AppLocalizations.of(context).tr('backupCreated')}: $path',
          ),
        ),
      );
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
    await ref.read(backupServiceProvider).restoreBackup(path);
    setState(() => _working = false);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppLocalizations.of(context).tr('backupRestored')),
        ),
      );
    }
  }

  Future<void> _importBackup() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['zip'],
    );
    if (result != null && result.files.first.path != null) {
      await _restoreBackup(result.files.first.path!);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final todayDone = _lastAutoBackupDate == _todayKey();
    final cs = Theme.of(context).colorScheme;
    final backupTime = _timeFromStoredValue(_backupSettings.autoBackupTime);

    return SingleChildScrollView(
      padding: _kSettingsPagePadding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _SettingsSectionCard(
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
          _kSettingsSectionGap,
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
          _kSettingsSectionGap,
          _SettingsSectionCard(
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
          _SettingsSectionCard(
            title: t.tr('availableBackups'),
            child:
                _loading
                    ? const CircularProgressIndicator()
                    : _backups.isEmpty
                    ? Text(t.tr('noBackups'))
                    : Column(
                      children:
                          _backups.map((b) {
                            final name = b.path.split('/').last;
                            return Card(
                              margin: const EdgeInsets.only(bottom: 8),
                              child: ListTile(
                                leading: const Icon(Icons.archive),
                                title: Text(name),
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

// ── Language Tab ───────────────────────────────

class _LanguageTab extends ConsumerWidget {
  const _LanguageTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final currentLocale = ref.watch(localeProvider);
    final t = AppLocalizations.of(context);

    return SingleChildScrollView(
      padding: _kSettingsPagePadding,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 400),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _SettingsSectionCard(
                title: t.tr('selectLanguage'),
                child: Column(
                  children:
                      supportedLocales.map((locale) {
                        final isSelected =
                            locale.languageCode == currentLocale.languageCode;
                        return Card(
                          margin: const EdgeInsets.only(bottom: 8),
                          color:
                              isSelected
                                  ? Theme.of(
                                    context,
                                  ).colorScheme.primaryContainer
                                  : null,
                          child: ListTile(
                            leading: Icon(
                              isSelected
                                  ? Icons.radio_button_checked
                                  : Icons.radio_button_unchecked,
                              color:
                                  isSelected
                                      ? Theme.of(context).colorScheme.primary
                                      : null,
                            ),
                            title: Text(
                              localeNames[locale.languageCode] ??
                                  locale.languageCode,
                              style: TextStyle(
                                fontWeight:
                                    isSelected
                                        ? FontWeight.bold
                                        : FontWeight.normal,
                              ),
                            ),
                            subtitle: Text(locale.languageCode.toUpperCase()),
                            onTap: () {
                              ref.read(localeProvider.notifier).state = locale;
                              ref
                                  .read(preferencesServiceProvider)
                                  .setString('locale', locale.languageCode);
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(t.tr('languageChanged')),
                                ),
                              );
                            },
                          ),
                        );
                      }).toList(),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ── Appearance Tab (Dark Mode) ────────────────

class _AppearanceTab extends ConsumerWidget {
  const _AppearanceTab();

  static const _presetColors = [
    (Color(0xFF3BACB6), 'Teal'),
    (Color(0xFF3B82F6), 'Blue'),
    (Color(0xFF8B5CF6), 'Purple'),
    (Color(0xFF10B981), 'Green'),
    (Color(0xFFF59E0B), 'Amber'),
    (Color(0xFFEF4444), 'Red'),
    (Color(0xFFEC4899), 'Pink'),
    (Color(0xFF6366F1), 'Indigo'),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final currentMode = ref.watch(themeModeProvider);
    final currentColor = ref.watch(themeColorProvider);
    final productImagesEnabledAsync = ref.watch(productImagesEnabledProvider);
    final productImagesEnabled = productImagesEnabledAsync.value ?? true;
    final posImageOnlyAsync = ref.watch(posImageOnlyModeProvider);
    final posImageOnlyMode = posImageOnlyAsync.value ?? false;
    final t = AppLocalizations.of(context);

    final modes = [
      (ThemeMode.light, t.tr('lightMode'), Icons.light_mode),
      (ThemeMode.dark, t.tr('darkMode'), Icons.dark_mode),
      (ThemeMode.system, t.tr('systemMode'), Icons.settings_brightness),
    ];
    final canUseWindowManager =
        Platform.isWindows || Platform.isLinux || Platform.isMacOS;

    return SingleChildScrollView(
      padding: _kSettingsPagePadding,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 400),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _SettingsSectionCard(
                title: t.tr('appearance'),
                child: Column(
                  children:
                      modes.map((entry) {
                        final (mode, label, icon) = entry;
                        final isSelected = currentMode == mode;
                        return Card(
                          margin: const EdgeInsets.only(bottom: 8),
                          color:
                              isSelected
                                  ? Theme.of(
                                    context,
                                  ).colorScheme.primaryContainer
                                  : null,
                          child: ListTile(
                            leading: Icon(
                              icon,
                              color:
                                  isSelected
                                      ? Theme.of(context).colorScheme.primary
                                      : null,
                            ),
                            title: Text(
                              label,
                              style: TextStyle(
                                fontWeight:
                                    isSelected
                                        ? FontWeight.bold
                                        : FontWeight.normal,
                              ),
                            ),
                            trailing:
                                isSelected
                                    ? Icon(
                                      Icons.check_circle,
                                      color:
                                          Theme.of(context).colorScheme.primary,
                                    )
                                    : null,
                            onTap: () {
                              ref.read(themeModeProvider.notifier).state = mode;
                              final modeStr = switch (mode) {
                                ThemeMode.dark => 'dark',
                                ThemeMode.system => 'system',
                                _ => 'light',
                              };
                              ref
                                  .read(preferencesServiceProvider)
                                  .setString('theme_mode', modeStr);
                            },
                          ),
                        );
                      }).toList(),
                ),
              ),
              _kSettingsSectionGap,
              // ── Accent color swatches ────────────────────────────────────
              _SettingsSectionCard(
                title: t.tr('themeColor'),
                child: Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: _presetColors.map((entry) {
                    final (color, label) = entry;
                    final isSelected = currentColor.toARGB32() == color.toARGB32();
                    return Tooltip(
                      message: label,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(24),
                        onTap: () async {
                          ref.read(themeColorProvider.notifier).state = color;
                          await ref
                              .read(preferencesServiceProvider)
                              .setString(
                                'theme_seed_color',
                                '${color.toARGB32()}',
                              );
                        },
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            CircleAvatar(
                              radius: 20,
                              backgroundColor: color,
                            ),
                            if (isSelected)
                              const Icon(
                                Icons.check,
                                color: Colors.white,
                                size: 18,
                              ),
                          ],
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ),
              _kSettingsSectionGap,
              // ── Product display mode ──────────────────────────────────────
              _SettingsSectionCard(
                title: t.tr('productDisplayMode'),
                child: DropdownButtonFormField<String>(
                  initialValue: !productImagesEnabled
                      ? 'text'
                      : posImageOnlyMode
                          ? 'image'
                          : 'imageAndText',
                  decoration: const InputDecoration(
                    border: OutlineInputBorder(),
                    contentPadding:
                        EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  ),
                  items: [
                    DropdownMenuItem(
                      value: 'image',
                      child: Text(t.tr('showImage')),
                    ),
                    DropdownMenuItem(
                      value: 'text',
                      child: Text(t.tr('showText')),
                    ),
                    DropdownMenuItem(
                      value: 'imageAndText',
                      child: Text(t.tr('showImageAndText')),
                    ),
                  ],
                  onChanged: (v) async {
                    final prefs = ref.read(preferencesServiceProvider);
                    switch (v) {
                      case 'image':
                        await prefs.setBool('product_images_enabled', true);
                        await prefs.setBool('pos_image_only_mode', true);
                        break;
                      case 'text':
                        await prefs.setBool('product_images_enabled', false);
                        await prefs.setBool('pos_image_only_mode', false);
                        break;
                      case 'imageAndText':
                        await prefs.setBool('product_images_enabled', true);
                        await prefs.setBool('pos_image_only_mode', false);
                        break;
                    }
                    ref.invalidate(productImagesEnabledProvider);
                    ref.invalidate(posImageOnlyModeProvider);
                  },
                ),
              ),
              if (canUseWindowManager) ...[
                _kSettingsSectionGap,
                _SettingsSectionCard(
                  child: OutlinedButton.icon(
                    onPressed: () async {
                      final isFull = await windowManager.isFullScreen();
                      await windowManager.setFullScreen(!isFull);
                    },
                    icon: const Icon(Icons.fullscreen),
                    label: Text(t.tr('toggleFullscreen')),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

// ── Others Tab ───────────────────────────────

class _OthersTab extends ConsumerWidget {
  const _OthersTab();

  Future<void> _checkForUpdates(BuildContext context, WidgetRef ref) async {
    final t = AppLocalizations.of(context);

    showDialog(
      context: context,
      barrierDismissible: false,
      builder:
          (ctx) => AlertDialog(
            content: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
                const SizedBox(width: 12),
                Text(t.tr('checkingForUpdates')),
              ],
            ),
          ),
    );

    final result = await ref.read(updateServiceProvider).checkForUpdates();
    if (context.mounted) {
      Navigator.of(context, rootNavigator: true).pop();
    }
    if (!context.mounted) return;

    final title = switch (result.status) {
      UpdateCheckStatus.upToDate => t.tr('appUpToDate'),
      UpdateCheckStatus.updateAvailable => t.tr('updateAvailable'),
      UpdateCheckStatus.updateRequired => t.tr('updateRequired'),
      UpdateCheckStatus.error => t.tr('updateCheckFailed'),
    };

    final details = <String>[
      '${t.tr('currentVersion')}: ${result.currentVersion}',
      if ((result.latestVersion ?? '').isNotEmpty)
        '${t.tr('latestVersion')}: ${result.latestVersion}',
      if ((result.releaseNotes ?? '').isNotEmpty) '',
      if ((result.releaseNotes ?? '').isNotEmpty)
        '${t.tr('releaseNotes')}:\n${result.releaseNotes}',
      if ((result.errorMessage ?? '').isNotEmpty) '',
      if ((result.errorMessage ?? '').isNotEmpty)
        '${t.tr('details')}: ${result.errorMessage}',
    ].join('\n');

    await showDialog(
      context: context,
      builder:
          (ctx) => AlertDialog(
            title: Text(title),
            content: SizedBox(width: 420, child: Text(details)),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: Text(t.tr('close')),
              ),
              if (result.hasUpdate && (result.downloadUrl ?? '').isNotEmpty)
                FilledButton.icon(
                  onPressed: () async {
                    final uri = Uri.parse(result.downloadUrl!);
                    await launchUrl(uri, mode: LaunchMode.externalApplication);
                    if (ctx.mounted) Navigator.pop(ctx);
                  },
                  icon: const Icon(Icons.system_update_alt),
                  label: Text(t.tr('downloadUpdate')),
                ),
            ],
          ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final shiftEnabledAsync = ref.watch(shiftFeatureEnabledProvider);
    final shiftEnabled = shiftEnabledAsync.value ?? false;
    final stockValidationAsync = ref.watch(stockValidationEnabledProvider);
    final stockValidationEnabled = stockValidationAsync.value ?? true;
    final authBypassEnabledAsync = ref.watch(authBypassEnabledProvider);
    final authBypassEnabled = authBypassEnabledAsync.value ?? false;
    final productCodeModeAsync = ref.watch(productCodeModeProvider);
    final productCodeMode = productCodeModeAsync.value ?? 'required';
    final recoveryKeyAsync = ref.watch(ownerRecoveryKeyProvider);
    final t = AppLocalizations.of(context);

    return SingleChildScrollView(
      padding: _kSettingsPagePadding,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 500),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // ── POS Behavior ──────────────────────────────────────────────
              _SettingsSectionCard(
                title: t.tr('posBehavior'),
                child: Column(
                  children: [
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(t.tr('enableShiftFeature')),
                      subtitle: Text(t.tr('enableShiftFeatureDesc')),
                      value: shiftEnabled,
                      onChanged: (v) async {
                        await ref
                            .read(preferencesServiceProvider)
                            .setBool('shift_feature_enabled', v);
                        ref.invalidate(shiftFeatureEnabledProvider);
                      },
                    ),
                    const Divider(height: 1),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(t.tr('stockValidation')),
                      subtitle: Text(t.tr('stockValidationDesc')),
                      value: stockValidationEnabled,
                      onChanged: (v) async {
                        await ref
                            .read(preferencesServiceProvider)
                            .setBool('stock_validation_enabled', v);
                        ref.invalidate(stockValidationEnabledProvider);
                      },
                    ),
                  ],
                ),
              ),
              _kSettingsSectionGap,
              // ── Product Settings ──────────────────────────────────────────
              _SettingsSectionCard(
                title: t.tr('productSettings'),
                subtitle: t.tr('productCodeFieldDesc'),
                child: DropdownButtonFormField<String>(
                  initialValue: productCodeMode,
                  decoration: const InputDecoration(isDense: true),
                  items: [
                    DropdownMenuItem(
                      value: 'required',
                      child: Text(t.tr('productCodeRequired')),
                    ),
                    DropdownMenuItem(
                      value: 'optional',
                      child: Text(t.tr('productCodeOptional')),
                    ),
                    DropdownMenuItem(
                      value: 'hidden',
                      child: Text(t.tr('productCodeHidden')),
                    ),
                  ],
                  onChanged: (v) async {
                    if (v == null) return;
                    await ref
                        .read(preferencesServiceProvider)
                        .setString('product_code_mode', v);
                    ref.invalidate(productCodeModeProvider);
                  },
                ),
              ),
              _kSettingsSectionGap,
              const _BarcodeGeneratorSection(),
              _kSettingsSectionGap,
              // ── Security & Access ─────────────────────────────────────────
              _SettingsSectionCard(
                title: t.tr('securityAccess'),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(t.tr('disableAuthentication')),
                      subtitle: Text(t.tr('disableAuthenticationDesc')),
                      value: authBypassEnabled,
                      onChanged: (v) async {
                        await ref
                            .read(preferencesServiceProvider)
                            .setBool('auth_bypass_enabled', v);
                        ref.invalidate(authBypassEnabledProvider);
                      },
                    ),
                    const Divider(height: 1),
                    const SizedBox(height: 12),
                    Text(
                      t.tr('ownerRecoveryKey'),
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      t.tr('ownerRecoveryKeyDesc'),
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const SizedBox(height: 12),
                    recoveryKeyAsync.when(
                      loading: () => const LinearProgressIndicator(),
                      error: (e, _) => Text('${t.tr('error')}: $e'),
                      data:
                          (key) => Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              SelectableText(
                                key,
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  letterSpacing: 0.4,
                                ),
                              ),
                              const SizedBox(height: 10),
                              Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: [
                                  OutlinedButton.icon(
                                    onPressed: () async {
                                      await Clipboard.setData(
                                        ClipboardData(text: key),
                                      );
                                      if (context.mounted) {
                                        ScaffoldMessenger.of(
                                          context,
                                        ).showSnackBar(
                                          SnackBar(
                                            content: Text(t.tr('copied')),
                                          ),
                                        );
                                      }
                                    },
                                    icon: const Icon(Icons.copy),
                                    label: Text(t.tr('copy')),
                                  ),
                                  OutlinedButton.icon(
                                    onPressed: () async {
                                      final next = await ref
                                          .read(recoveryKeyServiceProvider)
                                          .regenerateRecoveryKey(
                                            ref.read(
                                              preferencesServiceProvider,
                                            ),
                                          );
                                      ref.invalidate(ownerRecoveryKeyProvider);
                                      if (context.mounted) {
                                        ScaffoldMessenger.of(
                                          context,
                                        ).showSnackBar(
                                          SnackBar(
                                            content: Text(
                                              '${t.tr('recoveryKeyRegenerated')}: $next',
                                            ),
                                          ),
                                        );
                                      }
                                    },
                                    icon: const Icon(Icons.refresh),
                                    label: Text(t.tr('regenerateRecoveryKey')),
                                  ),
                                ],
                              ),
                            ],
                          ),
                    ),
                  ],
                ),
              ),
              _kSettingsSectionGap,
              // ── App Updates ───────────────────────────────────────────────
              _SettingsSectionCard(
                title: t.tr('appUpdates'),
                subtitle: t.tr('appUpdatesDesc'),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: OutlinedButton.icon(
                    onPressed: () => _checkForUpdates(context, ref),
                    icon: const Icon(Icons.system_update_alt),
                    label: Text(t.tr('checkForUpdates')),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ── Barcode Generator Section (inside Others tab) ─────────────────────────

class _BarcodeGeneratorSection extends ConsumerStatefulWidget {
  const _BarcodeGeneratorSection();

  @override
  ConsumerState<_BarcodeGeneratorSection> createState() =>
      _BarcodeGeneratorSectionState();
}

class _BarcodeGeneratorSectionState
    extends ConsumerState<_BarcodeGeneratorSection> {
  final _prefixCtrl = TextEditingController();
  final _startCtrl = TextEditingController();

  String _localFormat = 'ean13';
  String _localPrefix = '';
  bool _initialized = false;
  bool _resetting = false;

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  @override
  void dispose() {
    _prefixCtrl.dispose();
    _startCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadSettings() async {
    final service = ref.read(barcodeGeneratorServiceProvider);
    final format = await service.getFormat();
    final prefix = await service.getPrefix();
    final counter = await service.getCounter();
    if (!mounted) return;
    setState(() {
      _localFormat = format;
      _localPrefix = prefix;
      _prefixCtrl.text = prefix;
      _startCtrl.text = '$counter';
      _initialized = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final service = ref.read(barcodeGeneratorServiceProvider);
    final cs = Theme.of(context).colorScheme;

    return _SettingsSectionCard(
      title: t.tr('barcodeGenerator'),
      subtitle: t.tr('barcodeGeneratorDesc'),
      child: !_initialized
          ? const LinearProgressIndicator()
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // ── Format ──────────────────────────────────
                DropdownButtonFormField<String>(
                  key: ValueKey(_localFormat),
                  initialValue: _localFormat,
                  decoration: InputDecoration(
                    labelText: t.tr('barcodeGenFormat'),
                    isDense: true,
                  ),
                  items: [
                    DropdownMenuItem(
                      value: 'ean13',
                      child: Text(t.tr('barcodeGenFormatEan13')),
                    ),
                    DropdownMenuItem(
                      value: 'custom',
                      child: Text(t.tr('barcodeGenFormatCustom')),
                    ),
                  ],
                  onChanged: (v) async {
                    if (v == null) return;
                    await service.setFormat(v);
                    ref.invalidate(barcodeGenFormatProvider);
                    setState(() => _localFormat = v);
                  },
                ),
                const SizedBox(height: 12),

                // ── Prefix ──────────────────────────────────
                TextField(
                  controller: _prefixCtrl,
                  decoration: InputDecoration(
                    labelText: t.tr('barcodeGenPrefix'),
                    hintText: _localFormat == 'ean13'
                        ? t.tr('barcodeGenPrefixHintEan13')
                        : t.tr('barcodeGenPrefixHintCustom'),
                  ),
                  keyboardType: _localFormat == 'ean13'
                      ? TextInputType.number
                      : TextInputType.text,
                  inputFormatters: _localFormat == 'ean13'
                      ? [FilteringTextInputFormatter.digitsOnly]
                      : [],
                  onChanged: (v) async {
                    await service.setPrefix(v);
                    setState(() => _localPrefix = v);
                  },
                ),
                const SizedBox(height: 12),

                // ── Starting number ─────────────────────────
                TextField(
                  controller: _startCtrl,
                  decoration: InputDecoration(
                    labelText: t.tr('barcodeGenStartingNumber'),
                  ),
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  onEditingComplete: () async {
                    final n = int.tryParse(_startCtrl.text) ?? 1;
                    await service.resetCounter(n);
                    ref.invalidate(barcodeGenCounterProvider);
                    setState(() {});
                  },
                ),
                const SizedBox(height: 12),

                // ── Preview + Reset ─────────────────────────
                FutureBuilder<String>(
                  future: service.previewNext(
                    overrideFormat: _localFormat,
                    overridePrefix: _localPrefix,
                  ),
                  builder: (context, snap) {
                    final preview = snap.data ?? '…';
                    return Row(
                      children: [
                        Expanded(
                          child: Text.rich(
                            TextSpan(
                              children: [
                                TextSpan(
                                  text: '${t.tr('barcodeGenNextPreview')}: ',
                                  style: Theme.of(context)
                                      .textTheme
                                      .bodySmall
                                      ?.copyWith(color: cs.outline),
                                ),
                                TextSpan(
                                  text: preview,
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    color: cs.primary,
                                    fontSize: 13,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        OutlinedButton.icon(
                          onPressed: _resetting
                              ? null
                              : () async {
                                  final n =
                                      int.tryParse(_startCtrl.text) ?? 1;
                                  final messenger =
                                      ScaffoldMessenger.of(context);
                                  final msg = t.tr('barcodeGenCounterReset');
                                  setState(() => _resetting = true);
                                  await service.resetCounter(n);
                                  ref.invalidate(barcodeGenCounterProvider);
                                  if (mounted) {
                                    setState(() => _resetting = false);
                                    messenger.showSnackBar(
                                      SnackBar(content: Text(msg)),
                                    );
                                  }
                                },
                          icon: const Icon(Icons.refresh, size: 16),
                          label: Text(t.tr('barcodeGenResetCounter')),
                        ),
                      ],
                    );
                  },
                ),
              ],
            ),
    );
  }
}

// ── Font Settings Tab ─────────────────────────

class _FontSettingsTab extends ConsumerWidget {
  const _FontSettingsTab();

  static const _fontFamilies = [
    ('Default', 'Default'),
    ('NotoSans', 'Noto Sans'),
    ('NotoNaskhArabic', 'Noto Naskh Arabic'),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final currentFont = ref.watch(fontFamilyProvider);
    final effectiveCurrentFont =
        _fontFamilies.any((entry) => entry.$1 == currentFont)
            ? currentFont
            : 'Default';
    final currentSizeOffset = ref.watch(fontSizeOffsetProvider);
    final currentBold = ref.watch(fontBoldProvider);
    final t = AppLocalizations.of(context);

    return SingleChildScrollView(
      padding: _kSettingsPagePadding,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 500),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _SettingsSectionCard(
                title: t.tr('fontSettings'),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children:
                      _fontFamilies.map((fontEntry) {
                        final (fontValue, fontLabel) = fontEntry;
                        final isSelected = fontValue == effectiveCurrentFont;
                        return ChoiceChip(
                          label: Text(fontLabel),
                          selected: isSelected,
                          onSelected: (_) {
                            ref.read(fontFamilyProvider.notifier).state =
                                fontValue;
                            ref
                                .read(preferencesServiceProvider)
                                .setString('font_family', fontValue);
                          },
                        );
                      }).toList(),
                ),
              ),
              _kSettingsSectionGap,
              _SettingsSectionCard(
                title: t.tr('fontSize'),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${t.tr('fontScale')}: ${((1 + currentSizeOffset) * 100).round()}%',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                    Slider(
                      min: -0.15,
                      max: 0.40,
                      divisions: 11,
                      value: currentSizeOffset.clamp(-0.15, 0.40).toDouble(),
                      label: '${((1 + currentSizeOffset) * 100).round()}%',
                      onChanged: (v) {
                        ref.read(fontSizeOffsetProvider.notifier).state = v;
                        ref
                            .read(preferencesServiceProvider)
                            .setDouble('font_size_offset', v);
                      },
                    ),
                    Text(
                      t.tr('fontScaleHint'),
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              _kSettingsSectionGap,
              _SettingsSectionCard(
                child: SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(t.tr('boldText')),
                  subtitle: Text(t.tr('boldTextDesc')),
                  value: currentBold,
                  onChanged: (v) {
                    ref.read(fontBoldProvider.notifier).state = v;
                    ref
                        .read(preferencesServiceProvider)
                        .setBool('font_bold', v);
                  },
                ),
              ),
              _kSettingsSectionGap,
              _SettingsSectionCard(
                title: t.tr('preview'),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      t.tr('fontPreviewText'),
                      style: Theme.of(context).textTheme.bodyLarge,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      t.tr('fontPreviewBrandAr'),
                      style: Theme.of(context).textTheme.bodyLarge,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      t.tr('fontPreviewBrandEn'),
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ── Receipt Customization Tab ─────────────────

class _ReceiptCustomizationTab extends ConsumerStatefulWidget {
  const _ReceiptCustomizationTab();

  @override
  ConsumerState<_ReceiptCustomizationTab> createState() =>
      _ReceiptCustomizationTabState();
}

class _ReceiptCustomizationTabState
    extends ConsumerState<_ReceiptCustomizationTab> {
  bool _loading = true;
  String _logoPosition = 'top';
  double _fontSize = 9.0;
  bool _showTaxId = true;
  bool _showCustomerInfo = true;
  final _socialCtrl = TextEditingController();
  final _cf1LabelCtrl = TextEditingController();
  final _cf1ValueCtrl = TextEditingController();
  final _cf2LabelCtrl = TextEditingController();
  final _cf2ValueCtrl = TextEditingController();
  final _footerCtrl = TextEditingController();
  final _thankYouCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final svc = ref.read(receiptSettingsServiceProvider);
    final s = await svc.load();
    _logoPosition = s.logoPosition;
    _fontSize = s.fontSize;
    _showTaxId = s.showTaxId;
    _showCustomerInfo = s.showCustomerInfo;
    _socialCtrl.text = s.socialMedia ?? '';
    _cf1LabelCtrl.text = s.customField1Label ?? '';
    _cf1ValueCtrl.text = s.customField1Value ?? '';
    _cf2LabelCtrl.text = s.customField2Label ?? '';
    _cf2ValueCtrl.text = s.customField2Value ?? '';
    _thankYouCtrl.text = s.thankYouMessage ?? 'Thank you!';
    final profile = await ref.read(shopServiceProvider).getProfile();
    _footerCtrl.text = profile.receiptFooter ?? '';
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _save() async {
    final settings = ReceiptSettings(
      logoPosition: _logoPosition,
      fontSize: _fontSize,
      showTaxId: _showTaxId,
      showCustomerInfo: _showCustomerInfo,
      socialMedia:
          _socialCtrl.text.trim().isEmpty ? null : _socialCtrl.text.trim(),
      customField1Label:
          _cf1LabelCtrl.text.trim().isEmpty ? null : _cf1LabelCtrl.text.trim(),
      customField1Value:
          _cf1ValueCtrl.text.trim().isEmpty ? null : _cf1ValueCtrl.text.trim(),
      customField2Label:
          _cf2LabelCtrl.text.trim().isEmpty ? null : _cf2LabelCtrl.text.trim(),
      customField2Value:
          _cf2ValueCtrl.text.trim().isEmpty ? null : _cf2ValueCtrl.text.trim(),
      thankYouMessage:
          _thankYouCtrl.text.trim().isEmpty ? null : _thankYouCtrl.text.trim(),
    );
    await ref.read(receiptSettingsServiceProvider).save(settings);
    final profile = await ref.read(shopServiceProvider).getProfile();
    await ref
        .read(shopServiceProvider)
        .updateProfile(
          profile.copyWith(
            receiptFooter:
                _footerCtrl.text.trim().isEmpty
                    ? null
                    : _footerCtrl.text.trim(),
          ),
        );
    ref.invalidate(shopProfileProvider);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppLocalizations.of(context).tr('receiptSettingsSaved'),
          ),
        ),
      );
    }
  }

  @override
  void dispose() {
    _socialCtrl.dispose();
    _cf1LabelCtrl.dispose();
    _cf1ValueCtrl.dispose();
    _cf2LabelCtrl.dispose();
    _cf2ValueCtrl.dispose();
    _footerCtrl.dispose();
    _thankYouCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    final t = AppLocalizations.of(context);

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 500),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                t.tr('receiptCustomization'),
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 20),

              // Logo position
              Text(
                t.tr('logoPosition'),
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              SegmentedButton<String>(
                segments: [
                  ButtonSegment(value: 'top', label: Text(t.tr('top'))),
                  ButtonSegment(value: 'left', label: Text(t.tr('left'))),
                  ButtonSegment(value: 'none', label: Text(t.tr('none'))),
                ],
                selected: {_logoPosition},
                onSelectionChanged:
                    (v) => setState(() => _logoPosition = v.first),
              ),
              const SizedBox(height: 20),

              // Font size
              Text(
                t.tr('receiptFontSize'),
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children:
                    [7.0, 8.0, 9.0, 10.0, 11.0, 12.0].map((size) {
                      return ChoiceChip(
                        label: Text('${size.toInt()}pt'),
                        selected: _fontSize == size,
                        onSelected: (_) => setState(() => _fontSize = size),
                      );
                    }).toList(),
              ),
              const SizedBox(height: 20),

              // Toggles
              SwitchListTile(
                title: Text(t.tr('showTaxId')),
                value: _showTaxId,
                onChanged: (v) => setState(() => _showTaxId = v),
              ),
              SwitchListTile(
                title: Text(t.tr('showCustomerInfo')),
                value: _showCustomerInfo,
                onChanged: (v) => setState(() => _showCustomerInfo = v),
              ),
              const SizedBox(height: 16),

              // Social media
              TextField(
                controller: _socialCtrl,
                decoration: InputDecoration(
                  labelText: t.tr('socialMediaHandles'),
                  hintText: '@cave.technology',
                ),
                maxLines: 2,
              ),
              const SizedBox(height: 12),

              // Custom fields
              Text(
                t.tr('customFields'),
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _cf1LabelCtrl,
                      decoration: InputDecoration(
                        labelText: '${t.tr('label')} 1',
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _cf1ValueCtrl,
                      decoration: InputDecoration(
                        labelText: '${t.tr('value')} 1',
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _cf2LabelCtrl,
                      decoration: InputDecoration(
                        labelText: '${t.tr('label')} 2',
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _cf2ValueCtrl,
                      decoration: InputDecoration(
                        labelText: '${t.tr('value')} 2',
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // Thank you message
              TextField(
                controller: _thankYouCtrl,
                decoration: InputDecoration(labelText: t.tr('thankYouMessage')),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _footerCtrl,
                decoration: InputDecoration(labelText: t.tr('receiptFooter')),
                maxLines: 2,
              ),
              const SizedBox(height: 24),

              SizedBox(
                width: double.infinity,
                height: 48,
                child: FilledButton(
                  onPressed: _save,
                  child: Text(t.tr('save')),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ── Hardware Tab ───────────────────────────────

class _HardwareTab extends ConsumerStatefulWidget {
  const _HardwareTab();

  @override
  ConsumerState<_HardwareTab> createState() => _HardwareTabState();
}

class _HardwareTabState extends ConsumerState<_HardwareTab> {
  List<Printer> _printers = [];
  String? _selectedPrinterName;
  bool _loading = true;
  bool _saving = false;
  bool _testPrinting = false;
  String _testScanValue = '';
  final _scanCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadPrinters();
  }

  @override
  void dispose() {
    _scanCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadPrinters() async {
    setState(() => _loading = true);
    try {
      final printers = await Printing.listPrinters();
      final prefs = ref.read(preferencesServiceProvider);
      final preferred = await prefs.getString('preferred_printer_name');
      if (mounted) {
        setState(() {
          _printers = printers;
          _selectedPrinterName =
              (preferred == null || preferred.isEmpty) ? null : preferred;
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  String _printerType(Printer p) {
    final name = p.name.toLowerCase();
    if (name.contains('thermal') ||
        name.contains('receipt') ||
        name.contains('pos') ||
        name.contains('80mm') ||
        name.contains('58mm') ||
        name.contains('epson tm') ||
        name.contains('star tsp') ||
        name.contains('xp-')) {
      return 'thermal';
    }
    if (name.contains('label') ||
        name.contains('zebra') ||
        name.contains('brother') ||
        name.contains('dymo') ||
        name.contains('lp-') ||
        name.contains('tsc-')) {
      return 'label';
    }
    return 'standard';
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    final prefs = ref.read(preferencesServiceProvider);
    await prefs.setString('preferred_printer_name', _selectedPrinterName ?? '');
    ref.invalidate(preferredPrinterNameProvider);
    if (mounted) {
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppLocalizations.of(context).tr('printerSaved')),
        ),
      );
    }
  }

  Future<void> _testPrint() async {
    setState(() => _testPrinting = true);
    try {
      final printService = ref.read(printServiceProvider);
      await printService.printTestPage(
        preferredPrinterName: _selectedPrinterName,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(AppLocalizations.of(context).tr('testPrintSent')),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _testPrinting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final hasThermal = _printers.any((p) => _printerType(p) == 'thermal');

    return SingleChildScrollView(
      padding: _kSettingsPagePadding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Section 1: Printer selection ──
          _SettingsSectionCard(
            title: t.tr('printerSetup'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (_loading)
                  const Center(child: CircularProgressIndicator())
                else if (_printers.isEmpty)
                  Text(t.tr('noPrintersFound'))
                else ...[
                  RadioListTile<String?>(
                    title: Text(t.tr('autoDetect')),
                    value: null,
                    groupValue: _selectedPrinterName,
                    onChanged: (v) => setState(() => _selectedPrinterName = v),
                    dense: true,
                  ),
                  ..._printers.map((p) {
                    final type = _printerType(p);
                    final typeLabel = type == 'thermal'
                        ? t.tr('thermalReceiptPrinter')
                        : type == 'label'
                            ? t.tr('labelPrinter')
                            : t.tr('standardPrinter');
                    final typeColor = type == 'thermal'
                        ? Colors.teal
                        : type == 'label'
                            ? Colors.blue
                            : Colors.grey;
                    return RadioListTile<String?>(
                      title: Row(
                        children: [
                          Expanded(child: Text(p.name, overflow: TextOverflow.ellipsis)),
                          Chip(
                            label: Text(
                              typeLabel,
                              style: const TextStyle(fontSize: 11),
                            ),
                            backgroundColor:
                                typeColor.withValues(alpha: 0.15),
                            labelStyle: TextStyle(color: typeColor),
                            visualDensity: VisualDensity.compact,
                          ),
                        ],
                      ),
                      value: p.name,
                      groupValue: _selectedPrinterName,
                      onChanged: (v) =>
                          setState(() => _selectedPrinterName = v),
                      dense: true,
                    );
                  }),
                ],
                const SizedBox(height: 12),
                Row(
                  children: [
                    FilledButton(
                      onPressed: _saving ? null : _save,
                      child: _saving
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : Text(t.tr('save')),
                    ),
                    const SizedBox(width: 8),
                    OutlinedButton.icon(
                      onPressed:
                          (_testPrinting || _printers.isEmpty) ? null : _testPrint,
                      icon: _testPrinting
                          ? const SizedBox(
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.print, size: 16),
                      label: Text(t.tr('testPrint')),
                    ),
                    const Spacer(),
                    IconButton(
                      icon: const Icon(Icons.refresh),
                      tooltip: t.tr('refresh'),
                      onPressed: _loading ? null : _loadPrinters,
                    ),
                  ],
                ),
              ],
            ),
          ),
          _kSettingsSectionGap,

          // ── Section 2: Cash Drawer ──
          _SettingsSectionCard(
            title: t.tr('cashDrawer'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.point_of_sale,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                    const SizedBox(width: 8),
                    Expanded(child: Text(t.tr('cashDrawerInfo'))),
                  ],
                ),
                const SizedBox(height: 12),
                if (hasThermal)
                  Row(
                    children: [
                      const Icon(Icons.check_circle, color: Colors.green, size: 18),
                      const SizedBox(width: 6),
                      Text(
                        t.tr('cashDrawerPrinterFound'),
                        style: const TextStyle(color: Colors.green),
                      ),
                    ],
                  )
                else
                  Row(
                    children: [
                      Icon(
                        Icons.warning_amber_rounded,
                        color: Colors.orange.shade700,
                        size: 18,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        t.tr('cashDrawerNoPrinter'),
                        style: TextStyle(color: Colors.orange.shade700),
                      ),
                    ],
                  ),
              ],
            ),
          ),
          _kSettingsSectionGap,

          // ── Section 3: Barcode Scanner ──
          _SettingsSectionCard(
            title: t.tr('barcodeScanner'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.qr_code_scanner,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                    const SizedBox(width: 8),
                    Expanded(child: Text(t.tr('barcodeScannerInfo'))),
                  ],
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _scanCtrl,
                  decoration: InputDecoration(
                    labelText: t.tr('testScan'),
                    prefixIcon: const Icon(Icons.qr_code_2),
                    suffixIcon: _testScanValue.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear),
                            onPressed: () {
                              _scanCtrl.clear();
                              setState(() => _testScanValue = '');
                            },
                          )
                        : null,
                  ),
                  onChanged: (v) => setState(() => _testScanValue = v),
                ),
                if (_testScanValue.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      const Icon(Icons.check_circle, color: Colors.green, size: 16),
                      const SizedBox(width: 6),
                      Text(
                        _testScanValue,
                        style: const TextStyle(fontFamily: 'monospace'),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          _kSettingsSectionGap,

          // ── Section 4: Card Reader ──
          _SettingsSectionCard(
            title: t.tr('cardReaderSetup'),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.credit_card,
                  color: Theme.of(context).colorScheme.primary,
                ),
                const SizedBox(width: 8),
                Expanded(child: Text(t.tr('cardReaderInfo'))),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
