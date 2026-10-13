import 'dart:io';
import 'package:cave_pos/features/shared/premium_feature.dart';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'package:cave_pos/core/services/api_route.dart';
import 'package:cave_pos/core/l10n/app_localizations.dart';
import 'package:cave_pos/core/models/entities.dart';
import 'package:cave_pos/core/providers/providers.dart';
import 'package:cave_pos/core/services/branch_settings.dart';
import 'package:cave_pos/core/utils/image_compress.dart';
import 'package:cave_pos/features/shared/ltr_text.dart';
import 'package:url_launcher/url_launcher.dart';
import 'settings_shared.dart';
import 'shop_section.dart';
import 'whish_payment_section.dart';
import 'package:cave_pos/features/shared/cloud_error.dart';
import 'package:cave_pos/features/shared/skeleton.dart';

/// Settings > Shop. This computer has exactly one shop:
/// - not connected to a Cave account, it lives only here and is edited
///   offline (name, address, phone, tax ID, logo);
/// - connected, it is the Cave shop itself - the same one the web and the
///   mobile app edit - so every one of its settings is here, edited online
///   and then mirrored onto this computer (receipts, the till) so the shop
///   keeps working offline.
class ShopPage extends ConsumerWidget {
  const ShopPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);
    final shopId = ref.watch(cloudSyncLinkedShopIdProvider).valueOrNull;
    final online = ref.watch(isOnlineProvider).valueOrNull ?? true;
    final linked = shopId != null && shopId.isNotEmpty;

    return SingleChildScrollView(
      padding: kSettingsPagePadding,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const ShopConnectionCard(),
              kSettingsSectionGap,
              if (!linked) ...[
                const _LocalShopForm(),
                kSettingsSectionGap,
                const LocalWhishPaymentSection(),
              ] else if (!online)
                _OfflineShopSummary(note: t.tr('shopEditNeedsInternet'))
              else
                _CloudShopEditor(key: ValueKey(shopId)),
            ],
          ),
        ),
      ),
    );
  }
}

// ── Shared bits ─────────────────────────────────────────────────────────────

/// Lets the owner pick an image, shrinks it like product photos and keeps
/// it in the app's folder as `shop_logo_<time>` (the name
/// CloudSyncService treats as "picked here, upload it").
Future<String?> pickShopImage() => pickImageFile();

/// Picks an image into the app's folder. [keepOriginal] copies it as-is -
/// for a QR code, which recompressing could make unreadable - and names it
/// `whish_qr_<time>`, never taken for a new logo.
Future<String?> pickImageFile({bool keepOriginal = false}) async {
  final result = await FilePicker.platform.pickFiles(type: FileType.image);
  final path = result?.files.firstOrNull?.path;
  if (path == null) return null;
  try {
    final dir = Directory(
      p.join((await getApplicationSupportDirectory()).path, 'logos'),
    );
    if (!dir.existsSync()) dir.createSync(recursive: true);
    final stamp = DateTime.now().millisecondsSinceEpoch;
    if (keepOriginal) {
      final dest = p.join(
        dir.path,
        'whish_qr_$stamp${p.extension(path).toLowerCase()}',
      );
      await File(path).copy(dest);
      return dest;
    }
    final original = await File(path).readAsBytes();
    final compressed = await compressProductImage(original, maxSide: 800);
    final ext = compressed?.extension ?? p.extension(path).toLowerCase();
    final dest = p.join(dir.path, 'shop_logo_$stamp$ext');
    if (compressed != null && compressed.bytes.length < original.length) {
      await File(dest).writeAsBytes(compressed.bytes, flush: true);
    } else {
      await File(path).copy(dest);
    }
    return dest;
  } catch (_) {
    return null;
  }
}

ImageProvider? _imageFor({String? localPath, String? url}) {
  if (localPath != null && localPath.isNotEmpty) {
    if (localPath.startsWith('assets/')) return AssetImage(localPath);
    final f = File(localPath);
    if (f.existsSync()) return FileImage(f);
  }
  if (url != null && url.isNotEmpty) return NetworkImage(ApiRoute.image(url));
  return null;
}

class _LogoPicker extends StatelessWidget {
  const _LogoPicker({required this.image, required this.onPick, this.caption});
  final ImageProvider? image;
  final VoidCallback? onPick;
  final String? caption;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final cs = Theme.of(context).colorScheme;
    return Row(
      children: [
        InkWell(
          onTap: onPick,
          borderRadius: BorderRadius.circular(14),
          child: Container(
            width: 88,
            height: 88,
            decoration: BoxDecoration(
              color: cs.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: cs.outlineVariant),
              image:
                  image == null
                      ? null
                      : DecorationImage(
                        image: image!,
                        fit: BoxFit.cover,
                        onError: (_, _) {},
                      ),
            ),
            child:
                image == null
                    ? Icon(Icons.storefront, size: 36, color: cs.outline)
                    : null,
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              OutlinedButton.icon(
                onPressed: onPick,
                icon: const Icon(Icons.upload_outlined, size: 18),
                label: Text(t.tr('shopChangeLogo')),
              ),
              if (caption != null) ...[
                const SizedBox(height: 6),
                Text(caption!, style: Theme.of(context).textTheme.bodySmall),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

InputDecoration _field(String label, {IconData? icon, String? hint}) =>
    InputDecoration(
      labelText: label,
      helperText: hint,
      prefixIcon: icon == null ? null : Icon(icon, size: 20),
      border: const OutlineInputBorder(),
      isDense: true,
    );

class _SaveBar extends StatelessWidget {
  const _SaveBar({
    required this.saving,
    required this.onSave,
    required this.label,
  });
  final bool saving;
  final VoidCallback onSave;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Align(
        alignment: AlignmentDirectional.centerEnd,
        child: FilledButton.icon(
          style: FilledButton.styleFrom(minimumSize: const Size(180, 48)),
          onPressed: saving ? null : onSave,
          icon:
              saving
                  ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                  : const Icon(Icons.save_outlined),
          label: Text(label),
        ),
      ),
    );
  }
}

void _snack(BuildContext context, String text, {bool error = false}) {
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(text),
      backgroundColor:
          error ? Theme.of(context).colorScheme.error : Colors.green,
    ),
  );
}

// ── Not connected: the shop on this computer only ───────────────────────────

class _LocalShopForm extends ConsumerStatefulWidget {
  const _LocalShopForm();

  @override
  ConsumerState<_LocalShopForm> createState() => _LocalShopFormState();
}

class _LocalShopFormState extends ConsumerState<_LocalShopForm> {
  final _name = TextEditingController();
  final _nameAr = TextEditingController();
  final _address = TextEditingController();
  final _phone = TextEditingController();
  final _taxId = TextEditingController();
  ShopProfile? _profile;
  String? _logoPath;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final profile = await ref.read(shopServiceProvider).getProfile();
    if (!mounted) return;
    _name.text = profile.name;
    _nameAr.text = profile.nameAr ?? '';
    _address.text = profile.address ?? '';
    _phone.text = profile.phone ?? '';
    _taxId.text = profile.taxId ?? '';
    setState(() {
      _profile = profile;
      _logoPath = profile.logoPath;
    });
  }

  @override
  void dispose() {
    _name.dispose();
    _nameAr.dispose();
    _address.dispose();
    _phone.dispose();
    _taxId.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final t = AppLocalizations.of(context);
    if (_name.text.trim().isEmpty) {
      _snack(context, t.tr('shopNameRequired'), error: true);
      return;
    }
    setState(() => _saving = true);
    String? clean(TextEditingController c) =>
        c.text.trim().isEmpty ? null : c.text.trim();
    // copyWith keeps what this form doesn't show (base currency, receipt
    // footer, stock and scale settings) instead of blanking it.
    final updated = ShopProfile(
      name: _name.text.trim(),
      nameAr: clean(_nameAr),
      address: clean(_address),
      phone: clean(_phone),
      taxId: clean(_taxId),
      logoPath: _logoPath,
      receiptFooter: _profile!.receiptFooter,
      baseCurrency: _profile!.baseCurrency,
      cloudLogoUrl: _profile!.cloudLogoUrl,
      trackStock: _profile!.trackStock,
      scaleBarcodeConfig: _profile!.scaleBarcodeConfig,
    );
    await ref.read(shopServiceProvider).updateProfile(updated);
    ref.invalidate(shopProfileProvider);
    ref.invalidate(whishSettingsProvider);
    if (!mounted) return;
    setState(() {
      _saving = false;
      _profile = updated;
    });
    _snack(context, t.tr('shopProfileSaved'));
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    if (_profile == null) {
      return const Center(child: CircularProgressIndicator());
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SettingsSectionCard(
          icon: Icons.storefront_outlined,
          title: t.tr('shopDetailsTitle'),
          subtitle: t.tr('shopLocalDetailsBody'),
          child: Column(
            children: [
              _LogoPicker(
                image: _imageFor(
                  localPath: _logoPath,
                  url: _profile!.cloudLogoUrl,
                ),
                caption: t.tr('shopLogoCaption'),
                onPick: () async {
                  final path = await pickShopImage();
                  if (path != null) setState(() => _logoPath = path);
                },
              ),
              const SizedBox(height: 20),
              SettingsFieldPair(
                first: TextField(
                  controller: _name,
                  decoration: _field(
                    t.tr('shopName'),
                    icon: Icons.badge_outlined,
                  ),
                ),
                second: TextField(
                  controller: _nameAr,
                  textDirection: TextDirection.rtl,
                  decoration: _field(
                    t.tr('shopNameAr'),
                    icon: Icons.badge_outlined,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _address,
                decoration: _field(
                  t.tr('address'),
                  icon: Icons.location_on_outlined,
                ),
              ),
              const SizedBox(height: 12),
              SettingsFieldPair(
                first: TextField(
                  controller: _phone,
                  keyboardType: TextInputType.phone,
                  textDirection: TextDirection.ltr,
                  textAlign: ltrValueAlign(context),
                  decoration: _field(t.tr('phone'), icon: Icons.phone_outlined),
                ),
                second: TextField(
                  controller: _taxId,
                  textDirection: TextDirection.ltr,
                  textAlign: ltrValueAlign(context),
                  decoration: _field(t.tr('taxId'), icon: Icons.numbers),
                ),
              ),
            ],
          ),
        ),
        _SaveBar(
          saving: _saving,
          onSave: _save,
          label: t.tr('saveShopProfile'),
        ),
      ],
    );
  }
}

// ── Connected but offline ───────────────────────────────────────────────────

class _OfflineShopSummary extends ConsumerWidget {
  const _OfflineShopSummary({required this.note});
  final String note;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);
    final profile = ref.watch(shopProfileProvider).valueOrNull;
    Widget row(IconData icon, String label, String? value) => ListTile(
      dense: true,
      contentPadding: EdgeInsets.zero,
      leading: Icon(icon, size: 20),
      title: Text(label),
      subtitle: Text(
        value == null || value.isEmpty ? '—' : value,
        textDirection:
            icon == Icons.phone_outlined || icon == Icons.numbers
                ? TextDirection.ltr
                : null,
        textAlign:
            icon == Icons.phone_outlined || icon == Icons.numbers
                ? ltrValueAlign(context)
                : null,
      ),
    );
    return SettingsSectionCard(
      icon: Icons.storefront_outlined,
      title: t.tr('shopDetailsTitle'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SettingsOfflineNote(text: note),
          const SizedBox(height: 12),
          if (profile != null) ...[
            _LogoPicker(
              image: _imageFor(
                localPath: profile.logoPath,
                url: profile.cloudLogoUrl,
              ),
              onPick: null,
            ),
            const SizedBox(height: 8),
            row(Icons.badge_outlined, t.tr('shopName'), profile.name),
            row(Icons.badge_outlined, t.tr('shopNameAr'), profile.nameAr),
            row(Icons.location_on_outlined, t.tr('address'), profile.address),
            row(Icons.phone_outlined, t.tr('phone'), profile.phone),
            row(Icons.numbers, t.tr('taxId'), profile.taxId),
          ],
        ],
      ),
    );
  }
}

// ── Connected and online: the whole Cave shop ───────────────────────────────

const _days = [
  'monday',
  'tuesday',
  'wednesday',
  'thursday',
  'friday',
  'saturday',
  'sunday',
];

/// Same presets as the web's shop form.
const _themeColors = [
  '#E53E3E',
  '#DD6B20',
  '#3182CE',
  '#38A169',
  '#805AD5',
  '#D53F8C',
  '#5A67D8',
  '#2D3748',
];

Color _hex(String hex) =>
    Color(int.parse('FF${hex.replaceFirst('#', '')}', radix: 16));

class _CloudShopEditor extends ConsumerStatefulWidget {
  const _CloudShopEditor({super.key});

  @override
  ConsumerState<_CloudShopEditor> createState() => _CloudShopEditorState();
}

class _CloudShopEditorState extends ConsumerState<_CloudShopEditor> {
  Map<String, dynamic>? _original;
  String? _loadError;
  bool _saving = false;

  // Names, descriptions and addresses per language.
  final _text = <String, TextEditingController>{
    for (final lang in ['en', 'ar'])
      for (final key in ['name', 'description', 'address'])
        '$lang.$key': TextEditingController(),
  };
  final _phone = TextEditingController();
  final _whatsapp = TextEditingController();
  final _email = TextEditingController();
  final _facebook = TextEditingController();
  final _instagram = TextEditingController();
  final _area = TextEditingController();
  final _maps = TextEditingController();
  final _taxId = TextEditingController();
  final _scalePrefixes = TextEditingController();
  final _scaleNumbers = <String, TextEditingController>{
    for (final k in [
      'totalLength',
      'pluLength',
      'valueLength',
      'valueDecimals',
    ])
      k: TextEditingController(),
  };

  String? _imageUrl;
  String? _newLogoPath;
  List<String> _languages = ['en', 'ar'];
  String _defaultLanguage = 'en';
  bool _delivery = true;
  bool _takeaway = true;
  Map<String, bool> _checkout = {};
  bool _hoursEnabled = false;
  Map<String, Map<String, dynamic>> _schedule = {};
  bool _showCategoryImages = false;
  bool _compactGrid = false;
  String? _primaryColor;
  bool _trackStock = false;
  Map<String, dynamic> _paymentSettings = {};
  Map<String, dynamic> _whishPay = {};
  bool _scaleEnabled = false;
  String _scaleValueType = 'weightGrams';

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    for (final c in [
      ..._text.values,
      ..._scaleNumbers.values,
      _phone,
      _whatsapp,
      _email,
      _facebook,
      _instagram,
      _area,
      _maps,
      _taxId,
      _scalePrefixes,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loadError = null);
    final r = await ref.read(cloudSyncServiceProvider).fetchShopDocument();
    if (!mounted) return;
    if (r.shop == null) {
      setState(() => _loadError = r.error ?? 'error');
      return;
    }
    final shop = r.shop!;
    Map<String, dynamic> map(dynamic v) =>
        v is Map ? Map<String, dynamic>.from(v) : <String, dynamic>{};
    String str(dynamic v) => v == null ? '' : '$v';

    final translations = map(shop['translations']);
    for (final lang in ['en', 'ar']) {
      final tr = map(translations[lang]);
      for (final key in ['name', 'description', 'address']) {
        _text['$lang.$key']!.text = str(tr[key]);
      }
    }
    if (_text['en.name']!.text.isEmpty && _text['ar.name']!.text.isEmpty) {
      _text['en.name']!.text = str(shop['name']);
    }
    _phone.text = str(shop['phoneNumber']);
    _whatsapp.text = str(shop['whatsappNumber']);
    _email.text = str(shop['email']);
    _facebook.text = str(shop['facebookUrl']);
    _instagram.text = str(shop['instagramUrl']);
    _area.text = str(shop['area']);
    _maps.text = str(shop['mapsUrl']);
    _taxId.text = str(shop['taxId']);
    _imageUrl = shop['imageUrl'] as String?;

    final languageConfig = map(shop['languageConfig']);
    final langs = languageConfig['supportedLanguages'];
    _languages =
        langs is List && langs.isNotEmpty
            ? [for (final l in langs) '$l']
            : ['en', 'ar'];
    _defaultLanguage = str(languageConfig['defaultLanguage']);
    if (!_languages.contains(_defaultLanguage)) {
      _defaultLanguage = _languages.first;
    }

    final fulfillment = map(shop['fulfillmentOptions']);
    _delivery = fulfillment['delivery'] as bool? ?? true;
    _takeaway =
        fulfillment['takeaway'] as bool? ??
        fulfillment['pickup'] as bool? ??
        true;

    final checkout = map(shop['checkoutSettings']);
    _checkout = {
      for (final k in [
        'collectName',
        'nameRequired',
        'collectPhone',
        'phoneRequired',
        'collectTableNumber',
        'tableNumberRequired',
      ])
        k: checkout[k] as bool? ?? false,
    };

    final hours = map(shop['openingHours']);
    _hoursEnabled = hours['enabled'] as bool? ?? false;
    final schedule = map(hours['schedule']);
    _schedule = {
      for (final d in _days)
        d: {
          'isOpen': d != 'sunday',
          'open': '09:00',
          'close': '18:00',
          ...map(schedule[d]),
        },
    };

    final display = map(shop['displaySettings']);
    _showCategoryImages = display['showCategoryImages'] as bool? ?? false;
    _compactGrid = display['compactGrid'] as bool? ?? false;
    _primaryColor = map(shop['branding'])['primaryColor'] as String?;
    _trackStock = shop['stockTrackingEnabled'] as bool? ?? false;
    _paymentSettings = map(shop['paymentSettings']);
    _whishPay = map(shop['whishPay']);

    final scale = map(shop['scaleBarcodeConfig']);
    _scaleEnabled = scale['enabled'] as bool? ?? false;
    final prefixes = scale['prefixes'];
    _scalePrefixes.text = prefixes is List ? prefixes.join(', ') : '20, 21';
    const defaults = {
      'totalLength': 13,
      'pluLength': 5,
      'valueLength': 5,
      'valueDecimals': 0,
    };
    for (final e in defaults.entries) {
      _scaleNumbers[e.key]!.text = '${scale[e.key] ?? e.value}';
    }
    _scaleValueType = scale['valueType'] == 'price' ? 'price' : 'weightGrams';

    setState(() => _original = shop);
  }

  Future<void> _save() async {
    final t = AppLocalizations.of(context);
    final nameInDefault = _text['$_defaultLanguage.name']!.text.trim();
    if (nameInDefault.isEmpty) {
      _snack(context, t.tr('shopNameRequired'), error: true);
      return;
    }
    final original = _original!;
    Map<String, dynamic> map(dynamic v) =>
        v is Map ? Map<String, dynamic>.from(v) : <String, dynamic>{};

    // Start from what's online so languages and keys this page doesn't
    // show are kept.
    final translations = map(original['translations']);
    for (final lang in ['en', 'ar']) {
      translations[lang] = {
        ...map(translations[lang]),
        for (final key in ['name', 'description', 'address'])
          key: _text['$lang.$key']!.text.trim(),
      };
    }
    int num(String key, int fallback) =>
        int.tryParse(_scaleNumbers[key]!.text.trim()) ?? fallback;

    final shop = <String, dynamic>{
      'translations': translations,
      'phoneNumber': _phone.text.trim(),
      'whatsappNumber': _whatsapp.text.trim(),
      'email': _email.text.trim(),
      'facebookUrl': _facebook.text.trim(),
      'instagramUrl': _instagram.text.trim(),
      'area': _area.text.trim(),
      'mapsUrl': _maps.text.trim(),
      'taxId': _taxId.text.trim(),
      'languageConfig': {
        ...map(original['languageConfig']),
        'supportedLanguages': _languages,
        'defaultLanguage': _defaultLanguage,
      },
      'fulfillmentOptions': {'delivery': _delivery, 'takeaway': _takeaway},
      'checkoutSettings': {
        ...map(original['checkoutSettings']),
        ..._checkout,
        // A field that isn't asked for can't be required.
        'nameRequired': _checkout['collectName']! && _checkout['nameRequired']!,
        'phoneRequired':
            _checkout['collectPhone']! && _checkout['phoneRequired']!,
        'tableNumberRequired':
            _checkout['collectTableNumber']! &&
            _checkout['tableNumberRequired']!,
      },
      'openingHours': {
        ...map(original['openingHours']),
        'enabled': _hoursEnabled,
        'timezone': map(original['openingHours'])['timezone'] ?? 'Asia/Beirut',
        'schedule': _schedule,
      },
      'displaySettings': {
        ...map(original['displaySettings']),
        'showCategoryImages': _showCategoryImages,
        'compactGrid': _compactGrid,
      },
      'branding': {...map(original['branding']), 'primaryColor': _primaryColor},
      'stockTrackingEnabled': _trackStock,
      'paymentSettings': {
        ...map(original['paymentSettings']),
        ..._paymentSettings,
      },
      'scaleBarcodeConfig': {
        'enabled': _scaleEnabled,
        'prefixes': [
          for (final p in _scalePrefixes.text.split(','))
            if (p.trim().isNotEmpty) p.trim(),
        ],
        'totalLength': num('totalLength', 13),
        'pluLength': num('pluLength', 5),
        'valueLength': num('valueLength', 5),
        'valueType': _scaleValueType,
        'valueDecimals': num('valueDecimals', 0),
      },
    };

    setState(() => _saving = true);
    final r = await ref
        .read(cloudSyncServiceProvider)
        .saveShopDocument(shop, newLogoPath: _newLogoPath);
    if (!mounted) return;
    setState(() => _saving = false);
    if (r.success) {
      ref.invalidate(shopProfileProvider);
      ref.invalidate(whishSettingsProvider);
      ref.invalidate(cloudSyncLinkedShopNameProvider);
      _snack(context, t.tr('shopSavedEverywhere'));
      _newLogoPath = null;
      await _load();
    } else {
      _snack(context, cloudErrorText(t, r.error), error: true);
    }
  }

  Future<void> _pickTime(String day, String key) async {
    final parts = '${_schedule[day]![key]}'.split(':');
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(
        hour: int.tryParse(parts.first) ?? 9,
        minute: int.tryParse(parts.last) ?? 0,
      ),
      builder:
          (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
            child: child!,
          ),
    );
    if (picked == null) return;
    setState(() {
      _schedule[day]![key] =
          '${picked.hour.toString().padLeft(2, '0')}:'
          '${picked.minute.toString().padLeft(2, '0')}';
    });
  }

  Widget _switch(
    String title,
    bool value,
    ValueChanged<bool> onChanged, {
    String? subtitle,
  }) => SwitchListTile(
    contentPadding: EdgeInsets.zero,
    title: Text(title),
    subtitle: subtitle == null ? null : Text(subtitle),
    value: value,
    onChanged: onChanged,
  );

  Widget _ltrField(
    TextEditingController c,
    String label,
    IconData icon, {
    TextInputType? type,
  }) => TextField(
    controller: c,
    keyboardType: type,
    textDirection: TextDirection.ltr,
    textAlign: ltrValueAlign(context),
    decoration: _field(label, icon: icon),
  );

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    if (_loadError != null) {
      return SettingsSectionCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(cloudErrorText(t, _loadError)),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: _load,
              icon: const Icon(Icons.refresh),
              label: Text(t.tr('retry')),
            ),
          ],
        ),
      );
    }
    if (_original == null) {
      return const Padding(
        padding: EdgeInsets.all(24),
        child: SkeletonForm(fields: 8),
      );
    }
    final hasThemeColors = ref.watch(
      premiumFeatureAvailableProvider('THEME_COLORS'),
    );
    final showPremium =
        ref.watch(showPremiumFeaturesProvider).valueOrNull ?? true;

    Widget langFields(String lang) {
      final rtl = lang == 'ar';
      final suffix = rtl ? t.tr('shopArabicSuffix') : t.tr('shopEnglishSuffix');
      TextField field(
        String key,
        String label,
        IconData icon, {
        int lines = 1,
      }) => TextField(
        controller: _text['$lang.$key'],
        textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
        minLines: lines,
        maxLines: lines == 1 ? 1 : lines + 2,
        decoration: _field('$label $suffix', icon: icon),
      );
      return Column(
        children: [
          field('name', t.tr('shopName'), Icons.badge_outlined),
          const SizedBox(height: 12),
          field('description', t.tr('shopDescription'), Icons.notes, lines: 2),
          const SizedBox(height: 12),
          field('address', t.tr('address'), Icons.location_on_outlined),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // ── Identity ──
        SettingsSectionCard(
          icon: Icons.storefront_outlined,
          title: t.tr('shopDetailsTitle'),
          subtitle: t.tr('shopCloudDetailsBody'),
          child: Column(
            children: [
              _LogoPicker(
                image: _imageFor(localPath: _newLogoPath, url: _imageUrl),
                caption: t.tr('shopLogoCaption'),
                onPick: () async {
                  final path = await pickShopImage();
                  if (path != null) setState(() => _newLogoPath = path);
                },
              ),
              const SizedBox(height: 20),
              SettingsFieldPair(
                first: langFields('en'),
                second: langFields('ar'),
              ),
            ],
          ),
        ),
        kSettingsSectionGap,
        // ── Contact ──
        SettingsSectionCard(
          icon: Icons.contact_phone_outlined,
          title: t.tr('shopContactTitle'),
          subtitle: t.tr('shopContactBody'),
          child: Column(
            children: [
              SettingsFieldPair(
                first: _ltrField(
                  _phone,
                  t.tr('phone'),
                  Icons.phone_outlined,
                  type: TextInputType.phone,
                ),
                second: _ltrField(
                  _whatsapp,
                  t.tr('shopWhatsapp'),
                  Icons.chat_outlined,
                  type: TextInputType.phone,
                ),
              ),
              const SizedBox(height: 12),
              SettingsFieldPair(
                first: _ltrField(
                  _email,
                  t.tr('email'),
                  Icons.email_outlined,
                  type: TextInputType.emailAddress,
                ),
                second: _ltrField(_taxId, t.tr('taxId'), Icons.numbers),
              ),
              const SizedBox(height: 12),
              SettingsFieldPair(
                first: _ltrField(
                  _facebook,
                  t.tr('shopFacebook'),
                  Icons.facebook,
                  type: TextInputType.url,
                ),
                second: _ltrField(
                  _instagram,
                  t.tr('shopInstagram'),
                  Icons.camera_alt_outlined,
                  type: TextInputType.url,
                ),
              ),
              const SizedBox(height: 12),
              // Where it is: the shops directory and the Directions button.
              SettingsFieldPair(
                first: TextField(
                  controller: _area,
                  decoration: InputDecoration(
                    labelText: t.tr('shopArea'),
                    helperText: t.tr('shopAreaHint'),
                    prefixIcon: const Icon(Icons.place_outlined),
                  ),
                ),
                second: _ltrField(
                  _maps,
                  t.tr('shopMapsUrl'),
                  Icons.map_outlined,
                  type: TextInputType.url,
                ),
              ),
            ],
          ),
        ),
        kSettingsSectionGap,
        // ── Languages ──
        SettingsSectionCard(
          icon: Icons.translate,
          title: t.tr('shopLanguagesTitle'),
          subtitle: t.tr('shopLanguagesBody'),
          child: Row(
            children: [
              for (final (code, label) in const [
                ('en', 'English'),
                ('ar', 'العربية'),
              ]) ...[
                FilterChip(
                  label: Text(label),
                  selected: _languages.contains(code),
                  onSelected:
                      (on) => setState(() {
                        if (on) {
                          _languages = [..._languages, code];
                        } else if (_languages.length > 1) {
                          _languages = [
                            for (final l in _languages)
                              if (l != code) l,
                          ];
                          if (_defaultLanguage == code) {
                            _defaultLanguage = _languages.first;
                          }
                        }
                      }),
                ),
                const SizedBox(width: 8),
              ],
              const Spacer(),
              SizedBox(
                width: 200,
                child: DropdownButtonFormField<String>(
                  initialValue: _defaultLanguage,
                  decoration: _field(t.tr('shopDefaultLanguage')),
                  items: [
                    for (final l in _languages)
                      DropdownMenuItem(
                        value: l,
                        child: Text(l == 'ar' ? 'العربية' : 'English'),
                      ),
                  ],
                  onChanged:
                      (v) => setState(
                        () => _defaultLanguage = v ?? _defaultLanguage,
                      ),
                ),
              ),
            ],
          ),
        ),
        kSettingsSectionGap,
        // ── Online ordering ──
        SettingsSectionCard(
          icon: Icons.shopping_bag_outlined,
          title: t.tr('shopOrderingTitle'),
          subtitle: t.tr('shopOrderingBody'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 8,
                children: [
                  FilterChip(
                    avatar: const Icon(Icons.delivery_dining, size: 18),
                    label: Text(t.tr('shopDelivery')),
                    selected: _delivery,
                    // At least one way to get an order, like the web form.
                    onSelected:
                        (on) => setState(() {
                          _delivery = on;
                          if (!on && !_takeaway) _takeaway = true;
                        }),
                  ),
                  FilterChip(
                    avatar: const Icon(
                      Icons.shopping_basket_outlined,
                      size: 18,
                    ),
                    label: Text(t.tr('shopTakeaway')),
                    selected: _takeaway,
                    onSelected:
                        (on) => setState(() {
                          _takeaway = on;
                          if (!on && !_delivery) _delivery = true;
                        }),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                t.tr('shopCheckoutAsk'),
                style: Theme.of(context).textTheme.labelLarge,
              ),
              for (final (collect, required, label) in [
                ('collectName', 'nameRequired', t.tr('shopAskName')),
                ('collectPhone', 'phoneRequired', t.tr('shopAskPhone')),
                (
                  'collectTableNumber',
                  'tableNumberRequired',
                  t.tr('shopAskTable'),
                ),
              ])
                Row(
                  children: [
                    Expanded(
                      child: CheckboxListTile(
                        contentPadding: EdgeInsets.zero,
                        controlAffinity: ListTileControlAffinity.leading,
                        title: Text(label),
                        value: _checkout[collect],
                        onChanged:
                            (v) =>
                                setState(() => _checkout[collect] = v ?? false),
                      ),
                    ),
                    if (_checkout[collect]!)
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(t.tr('shopRequired')),
                          Switch(
                            value: _checkout[required]!,
                            onChanged:
                                (v) => setState(() => _checkout[required] = v),
                          ),
                        ],
                      ),
                  ],
                ),
            ],
          ),
        ),
        kSettingsSectionGap,
        // ── Payments (Whish) ──
        CloudWhishPaymentSection(
          value: _paymentSettings,
          onChanged: (v) => setState(() => _paymentSettings = v),
          whishPay: _whishPay,
          currency:
              (_original!['currencyConfig'] as Map?)?['baseCurrency']
                  as String? ??
              'USD',
        ),
        _OwnDomainCard(customDomain: _original!['customDomain'] as Map?),
        kSettingsSectionGap,
        _WebsiteCard(published: _original!['website'] is Map),
        kSettingsSectionGap,
        const _BranchCard(),
        kSettingsSectionGap,
        // ── Opening hours ──
        SettingsSectionCard(
          icon: Icons.schedule,
          title: t.tr('shopHoursTitle'),
          trailing: Switch(
            value: _hoursEnabled,
            onChanged: (v) => setState(() => _hoursEnabled = v),
          ),
          child:
              !_hoursEnabled
                  ? Text(
                    t.tr('shopHoursOff'),
                    style: Theme.of(context).textTheme.bodySmall,
                  )
                  : Column(
                    children: [
                      // Same hours every day: Monday's to the rest (as the web).
                      Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: TextButton.icon(
                          icon: const Icon(Icons.content_copy, size: 16),
                          label: Text(t.tr('hoursCopyMonday')),
                          onPressed:
                              () => setState(() {
                                final monday = _schedule['monday'];
                                if (monday == null) return;
                                for (final d in _days) {
                                  if (d != 'monday') _schedule[d] = {...monday};
                                }
                              }),
                        ),
                      ),
                      for (final day in _days)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 2),
                          child: Row(
                            children: [
                              SizedBox(
                                width: 130,
                                child: Text(t.tr('day_$day')),
                              ),
                              Switch(
                                value: _schedule[day]!['isOpen'] == true,
                                onChanged:
                                    (v) => setState(
                                      () => _schedule[day]!['isOpen'] = v,
                                    ),
                              ),
                              const SizedBox(width: 12),
                              if (_schedule[day]!['isOpen'] == true) ...[
                                OutlinedButton(
                                  onPressed: () => _pickTime(day, 'open'),
                                  child: LtrText('${_schedule[day]!['open']}'),
                                ),
                                const Padding(
                                  padding: EdgeInsets.symmetric(horizontal: 8),
                                  child: Text('–'),
                                ),
                                OutlinedButton(
                                  onPressed: () => _pickTime(day, 'close'),
                                  child: LtrText('${_schedule[day]!['close']}'),
                                ),
                              ] else
                                Text(
                                  t.tr('shopClosed'),
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                            ],
                          ),
                        ),
                    ],
                  ),
        ),
        kSettingsSectionGap,
        // ── Storefront look ──
        SettingsSectionCard(
          icon: Icons.palette_outlined,
          title: t.tr('shopStorefrontTitle'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _switch(
                t.tr('shopShowCategoryImages'),
                _showCategoryImages,
                (v) => setState(() => _showCategoryImages = v),
                subtitle: t.tr('shopShowCategoryImagesHint'),
              ),
              _switch(
                t.tr('shopCompactGrid'),
                _compactGrid,
                (v) => setState(() => _compactGrid = v),
                subtitle: t.tr('shopCompactGridHint'),
              ),
              if (hasThemeColors || showPremium) ...[
                const SizedBox(height: 8),
                Text(
                  t.tr('shopThemeColor'),
                  style: Theme.of(context).textTheme.labelLarge,
                ),
                if (!hasThemeColors)
                  const PremiumFeature(
                    feature: 'THEME_COLORS',
                    child: SizedBox.shrink(),
                  ),
                const SizedBox(height: 8),
                Opacity(
                  opacity: hasThemeColors ? 1 : 0.4,
                  child: Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      _ColorDot(
                        color: null,
                        selected: _primaryColor == null,
                        onTap:
                            hasThemeColors
                                ? () => setState(() => _primaryColor = null)
                                : null,
                      ),
                      for (final c in _themeColors)
                        _ColorDot(
                          color: _hex(c),
                          selected: _primaryColor?.toUpperCase() == c,
                          onTap:
                              hasThemeColors
                                  ? () => setState(() => _primaryColor = c)
                                  : null,
                        ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
        kSettingsSectionGap,
        // ── Till: stock and scale ──
        SettingsSectionCard(
          icon: Icons.point_of_sale_outlined,
          title: t.tr('shopTillTitle'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _switch(
                t.tr('shopTrackStock'),
                _trackStock,
                (v) => setState(() => _trackStock = v),
                subtitle: t.tr('shopTrackStockHint'),
              ),
              _switch(
                t.tr('shopScaleBarcodes'),
                _scaleEnabled,
                (v) => setState(() => _scaleEnabled = v),
                subtitle: t.tr('shopScaleBarcodesHint'),
              ),
              if (_scaleEnabled) ...[
                const SizedBox(height: 8),
                SettingsFieldPair(
                  first: _ltrField(
                    _scalePrefixes,
                    t.tr('shopScalePrefixes'),
                    Icons.qr_code,
                  ),
                  second: DropdownButtonFormField<String>(
                    initialValue: _scaleValueType,
                    decoration: _field(t.tr('shopScaleValueType')),
                    items: [
                      DropdownMenuItem(
                        value: 'weightGrams',
                        child: Text(t.tr('shopScaleWeight')),
                      ),
                      DropdownMenuItem(
                        value: 'price',
                        child: Text(t.tr('shopScalePrice')),
                      ),
                    ],
                    onChanged:
                        (v) => setState(
                          () => _scaleValueType = v ?? 'weightGrams',
                        ),
                  ),
                ),
                const SizedBox(height: 12),
                SettingsFieldPair(
                  first: SettingsFieldPair(
                    first: _ltrField(
                      _scaleNumbers['totalLength']!,
                      t.tr('shopScaleTotal'),
                      Icons.straighten,
                      type: TextInputType.number,
                    ),
                    second: _ltrField(
                      _scaleNumbers['pluLength']!,
                      t.tr('shopScalePlu'),
                      Icons.tag,
                      type: TextInputType.number,
                    ),
                  ),
                  second: SettingsFieldPair(
                    first: _ltrField(
                      _scaleNumbers['valueLength']!,
                      t.tr('shopScaleValueLength'),
                      Icons.scale_outlined,
                      type: TextInputType.number,
                    ),
                    second: _ltrField(
                      _scaleNumbers['valueDecimals']!,
                      t.tr('shopScaleDecimals'),
                      Icons.exposure,
                      type: TextInputType.number,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        _SaveBar(saving: _saving, onSave: _save, label: t.tr('shopSaveOnline')),
      ],
    );
  }
}

class _ColorDot extends StatelessWidget {
  const _ColorDot({required this.color, required this.selected, this.onTap});
  final Color? color;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return InkWell(
      onTap: onTap,
      customBorder: const CircleBorder(),
      child: Container(
        width: 34,
        height: 34,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: color ?? cs.surfaceContainerHighest,
          border: Border.all(
            color: selected ? cs.primary : cs.outlineVariant,
            width: selected ? 3 : 1,
          ),
        ),
        child:
            color == null
                ? Icon(Icons.format_color_reset, size: 16, color: cs.outline)
                : selected
                ? const Icon(Icons.check, size: 16, color: Colors.white)
                : null,
      ),
    );
  }
}

/// The shop page's design (website builder): whether one is published,
/// and the editor on the web (themes, sections, pictures, preview).
class _WebsiteCard extends ConsumerWidget {
  const _WebsiteCard({required this.published});
  final bool published;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);
    final shopId = ref.watch(cloudSyncLinkedShopIdProvider).valueOrNull ?? '';
    return SettingsSectionCard(
      icon: Icons.web,
      title: t.tr('websiteTitle'),
      subtitle: t.tr('websiteBody'),
      child: Wrap(
        spacing: 12,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          SettingsStatusChip(
            label: t.tr(published ? 'websiteStatusLive' : 'websiteStatusUsual'),
            icon: published ? Icons.check_circle_outline : Icons.web_asset,
            positive: published,
          ),
          OutlinedButton.icon(
            onPressed:
                shopId.isEmpty
                    ? null
                    : () => launchUrl(
                      Uri.https('shops.cave.technology', '/s/$shopId/website', {
                        'lang': t.locale.languageCode,
                      }),
                      mode: LaunchMode.externalApplication,
                    ),
            icon: const Icon(Icons.open_in_new, size: 16),
            label: Text(t.tr('websiteDesign')),
          ),
        ],
      ),
    );
  }
}

/// The shop's own domain (www.myshop.com): its status here, set up and
/// managed on the web (Settings > Your own domain) where DNS records are
/// shown and checked.
class _OwnDomainCard extends ConsumerWidget {
  const _OwnDomainCard({required this.customDomain});
  final Map? customDomain;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);
    final shopId = ref.watch(cloudSyncLinkedShopIdProvider).valueOrNull ?? '';
    final domain = customDomain?['domain'] as String?;
    final status = customDomain?['status'] as String?;
    return SettingsSectionCard(
      icon: Icons.language,
      title: t.tr('ownDomainTitle'),
      subtitle: t.tr('ownDomainBody'),
      child: Wrap(
        spacing: 12,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          if (domain != null) ...[
            Text(domain, textDirection: TextDirection.ltr),
            SettingsStatusChip(
              label: t.tr('ownDomainStatus_${status ?? 'pending_dns'}'),
              icon:
                  status == 'active'
                      ? Icons.check_circle_outline
                      : Icons.hourglass_top,
              positive: status == 'active',
            ),
          ] else
            Text(t.tr('ownDomainNone')),
          OutlinedButton.icon(
            onPressed:
                shopId.isEmpty
                    ? null
                    : () => launchUrl(
                      Uri.https('shops.cave.technology', '/s/$shopId/website', {
                        'tab': 'look',
                        'lang': t.locale.languageCode,
                      }),
                      mode: LaunchMode.externalApplication,
                    ),
            icon: const Icon(Icons.open_in_new, size: 16),
            label: Text(t.tr('ownDomainManage')),
          ),
        ],
      ),
    );
  }
}

/// Which branch this computer belongs to. Its sales are tagged with it in
/// the cloud (reports per branch) and its receipts show the branch name,
/// address and phone. Listing needs internet; the choice is kept locally.
class _BranchCard extends ConsumerStatefulWidget {
  const _BranchCard();

  @override
  ConsumerState<_BranchCard> createState() => _BranchCardState();
}

class _BranchCardState extends ConsumerState<_BranchCard> {
  ShopBranch? _current;
  List<ShopBranch>? _branches;
  bool _loading = true;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _failed = false;
    });
    final current = await ThisBranch.load();
    List<ShopBranch>? branches;
    var failed = false;
    try {
      final shopId = await ref.read(cloudSyncServiceProvider).getLinkedShopId();
      if (shopId != null) {
        branches = await ref
            .read(cloudSyncServiceProvider)
            .fetchBranches(shopId);
      }
    } catch (_) {
      failed = true;
    }
    if (!mounted) return;
    setState(() {
      _current = current;
      _branches = branches;
      _failed = failed;
      _loading = false;
    });
    // Keep the saved copy fresh (renamed branch, new address).
    if (current != null && branches != null) {
      final fresh = branches.where((b) => b.id == current.id).firstOrNull;
      if (fresh != null) await ThisBranch.save(fresh);
      if (mounted && fresh != null) setState(() => _current = fresh);
    }
  }

  Future<void> _choose(String? id) async {
    final branch = _branches?.where((b) => b.id == id).firstOrNull;
    await ThisBranch.save(branch);
    if (mounted) setState(() => _current = branch);
    // Stock per branch: this till now shows its new branch's stock.
    if (await StockPerBranch.enabled()) {
      await ref.read(cloudSyncServiceProvider).syncProductsFromCloud();
      ref.invalidate(productListProvider);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final arabic = t.locale.languageCode == 'ar';
    final branches = _branches ?? const <ShopBranch>[];
    final shopId = ref.watch(cloudSyncLinkedShopIdProvider).valueOrNull ?? '';
    // Keep a saved branch selectable even if the list couldn't load.
    final options = [
      ...branches,
      if (_current != null && !branches.any((b) => b.id == _current!.id))
        _current!,
    ];
    return SettingsSectionCard(
      icon: Icons.account_tree_outlined,
      title: t.tr('branchThisComputer'),
      subtitle: t.tr('branchThisComputerBody'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (_loading)
            const LinearProgressIndicator()
          else if (options.isEmpty)
            Wrap(
              spacing: 12,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(t.tr(_failed ? 'branchLoadFailed' : 'branchNone')),
                if (_failed)
                  TextButton(onPressed: _load, child: Text(t.tr('retry')))
                else
                  OutlinedButton.icon(
                    onPressed:
                        shopId.isEmpty
                            ? null
                            : () => launchUrl(
                              Uri.https(
                                'shops.cave.technology',
                                '/s/$shopId/branches',
                                {'lang': t.locale.languageCode},
                              ),
                              mode: LaunchMode.externalApplication,
                            ),
                    icon: const Icon(Icons.open_in_new, size: 16),
                    label: Text(t.tr('ownDomainManage')),
                  ),
              ],
            )
          else ...[
            DropdownButtonFormField<String>(
              key: ValueKey(_current?.id),
              initialValue: _current?.id ?? '',
              decoration: InputDecoration(
                labelText: t.tr('branchLabel'),
                border: const OutlineInputBorder(),
              ),
              items: [
                DropdownMenuItem(value: '', child: Text(t.tr('branchNoneSet'))),
                for (final b in options)
                  DropdownMenuItem(
                    value: b.id,
                    child: Text(b.localizedName(arabic: arabic)),
                  ),
              ],
              onChanged: (v) => _choose(v == null || v.isEmpty ? null : v),
            ),
            if (_failed) ...[
              const SizedBox(height: 8),
              Text(
                t.tr('branchLoadFailed'),
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ],
        ],
      ),
    );
  }
}
