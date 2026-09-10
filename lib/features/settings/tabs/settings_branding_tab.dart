import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:cave_pos/core/models/entities.dart';
import 'package:cave_pos/core/providers/providers.dart';
import 'package:cave_pos/core/l10n/app_localizations.dart';
import 'package:cave_pos/features/settings/tabs/settings_shared.dart';
import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

class SettingsBrandingTab extends ConsumerStatefulWidget {
  const SettingsBrandingTab({super.key});

  @override
  ConsumerState<SettingsBrandingTab> createState() => _SettingsBrandingTabState();
}

class _SettingsBrandingTabState extends ConsumerState<SettingsBrandingTab> {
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

    // Push to cloud if sync is enabled
    final cloudSync = ref.read(cloudSyncServiceProvider);
    final syncEnabled = await cloudSync.isSyncEnabled();
    if (syncEnabled) {
      final ok = await cloudSync.pushShopProfileToCloud();
      if (!ok && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(AppLocalizations.of(context).tr('cloudSyncFailed')),
          ),
        );
      }
    }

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
      padding: kSettingsPagePadding,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 500),
          child: Column(
            children: [
              SettingsSectionCard(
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
              kSettingsSectionGap,
              SettingsSectionCard(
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
