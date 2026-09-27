import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:cave_pos/core/providers/providers.dart';
import 'package:cave_pos/core/l10n/app_localizations.dart';
import 'package:cave_pos/core/services/update_service.dart';
import 'package:url_launcher/url_launcher.dart';
import 'settings_shared.dart';

class OthersTab extends ConsumerWidget {
  const OthersTab({super.key});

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
      padding: kSettingsPagePadding,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 500),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SettingsSectionCard(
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
              kSettingsSectionGap,
              SettingsSectionCard(
                title: t.tr('productSettings'),
                subtitle: t.tr('productCodeFieldDesc'),
                child: DropdownButtonFormField<String>(
                  isExpanded: true,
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
              kSettingsSectionGap,
              const BarcodeGeneratorSection(),
              kSettingsSectionGap,
              SettingsSectionCard(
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
              kSettingsSectionGap,
              SettingsSectionCard(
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

class BarcodeGeneratorSection extends ConsumerStatefulWidget {
  const BarcodeGeneratorSection({super.key});

  @override
  ConsumerState<BarcodeGeneratorSection> createState() =>
      _BarcodeGeneratorSectionState();
}

class _BarcodeGeneratorSectionState
    extends ConsumerState<BarcodeGeneratorSection> {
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

    return SettingsSectionCard(
      title: t.tr('barcodeGenerator'),
      subtitle: t.tr('barcodeGeneratorDesc'),
      child: !_initialized
          ? const LinearProgressIndicator()
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                DropdownButtonFormField<String>(
                  isExpanded: true,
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
