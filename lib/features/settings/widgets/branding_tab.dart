import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:cave_pos/features/shared/ltr_text.dart';
import 'package:cave_pos/core/models/entities.dart';
import 'package:cave_pos/core/providers/providers.dart';
import 'package:cave_pos/core/l10n/app_localizations.dart';
import 'package:file_picker/file_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'settings_shared.dart';

class BrandingTab extends ConsumerStatefulWidget {
  const BrandingTab({super.key});

  @override
  ConsumerState<BrandingTab> createState() => _BrandingTabState();
}

class _BrandingTabState extends ConsumerState<BrandingTab> {
  final _nameCtrl = TextEditingController();
  final _addressCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _taxIdCtrl = TextEditingController();
  String _baseCurrency = 'USD';
  String? _receiptFooter;
  String? _logoPath;
  String? _cloudLogoUrl;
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
    _cloudLogoUrl =
        (profile.cloudLogoUrl?.isNotEmpty == true)
            ? profile.cloudLogoUrl
            : null;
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
    // A shop linked to the owner's account is edited online, so this
    // computer and the shop on mobile/web never disagree. Not linked:
    // it's purely local and works offline.
    final shopId = await ref.read(cloudSyncServiceProvider).getLinkedShopId();
    final linked = shopId != null && shopId.isNotEmpty;
    if (linked && !(ref.read(isOnlineProvider).valueOrNull ?? true)) {
      if (mounted) {
        final t = AppLocalizations.of(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(t.tr('shopOfflineLinked').replaceAll('{shop}', profile.name)),
            backgroundColor: Theme.of(context).colorScheme.error,
          ),
        );
      }
      return;
    }

    await ref.read(shopServiceProvider).updateProfile(profile);
    ref.invalidate(shopProfileProvider);

    final pushed =
        !linked ||
        await ref.read(cloudSyncServiceProvider).pushShopProfileToCloud();

    if (mounted) {
      final t = AppLocalizations.of(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(t.tr(pushed ? 'shopProfileSaved' : 'shopSaveOnlineFailed')),
          backgroundColor: pushed ? null : Theme.of(context).colorScheme.error,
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
    final cs = Theme.of(context).colorScheme;

    // Observe cloud-link state — lock fields if linked
    final shopIdAsync = ref.watch(cloudSyncLinkedShopIdProvider);
    final isCloudLinked =
        shopIdAsync.value != null && shopIdAsync.value!.isNotEmpty;

    return SingleChildScrollView(
      padding: kSettingsPagePadding,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 500),
          child: Column(
            children: [
              // ── Cloud Sync Banner ──────────────────────────
              if (isCloudLinked)
                Container(
                  margin: const EdgeInsets.only(bottom: 16),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: cs.primaryContainer.withValues(alpha: 0.4),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: cs.primary.withValues(alpha: 0.3),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.cloud_sync, color: cs.primary, size: 18),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          t.tr('brandingCloudSyncNote'),
                          style: Theme.of(
                            context,
                          ).textTheme.bodySmall?.copyWith(color: cs.primary),
                        ),
                      ),
                    ],
                  ),
                ),

              // ── Logo ──────────────────────────────────────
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
                                  : _cloudLogoUrl != null
                                  ? ClipRRect(
                                    borderRadius: BorderRadius.circular(12),
                                    child: Image.network(
                                      _cloudLogoUrl!,
                                      fit: BoxFit.cover,
                                      errorBuilder:
                                          (_, __, ___) =>
                                              const Icon(Icons.store, size: 48),
                                    ),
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

              // ── Text Fields ────────────────────────────────
              SettingsSectionCard(
                child: Column(
                  children: [
                    TextField(
                      controller: _nameCtrl,
                      decoration: InputDecoration(
                        labelText: t.tr('shopName'),
                        suffixIcon:
                            isCloudLinked
                                ? const Icon(
                                  Icons.cloud_upload_outlined,
                                  size: 16,
                                )
                                : null,
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _addressCtrl,
                      decoration: InputDecoration(
                        labelText: t.tr('address'),
                        suffixIcon:
                            isCloudLinked
                                ? const Icon(
                                  Icons.cloud_upload_outlined,
                                  size: 16,
                                )
                                : null,
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _phoneCtrl,
                      textDirection: TextDirection.ltr,
                      textAlign: ltrValueAlign(context),
                      decoration: InputDecoration(
                        labelText: t.tr('phone'),
                        suffixIcon:
                            isCloudLinked
                                ? const Icon(
                                  Icons.cloud_upload_outlined,
                                  size: 16,
                                )
                                : null,
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _taxIdCtrl,
                      textDirection: TextDirection.ltr,
                      textAlign: ltrValueAlign(context),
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
                  child: Text(
                    isCloudLinked
                        ? t.tr('saveAndSync')
                        : t.tr('saveShopProfile'),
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
