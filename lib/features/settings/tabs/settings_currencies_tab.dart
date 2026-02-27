import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:cave_pos/core/models/entities.dart';
import 'package:cave_pos/core/providers/providers.dart';
import 'package:cave_pos/core/l10n/app_localizations.dart';
import 'package:cave_pos/features/settings/tabs/settings_shared.dart';

class SettingsCurrenciesTab extends ConsumerStatefulWidget {
  const SettingsCurrenciesTab({super.key});

  @override
  ConsumerState<SettingsCurrenciesTab> createState() =>
      _SettingsCurrenciesTabState();
}

class _SettingsCurrenciesTabState extends ConsumerState<SettingsCurrenciesTab> {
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
            padding: kSettingsPagePadding,
            children: [
              SettingsSectionCard(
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
              kSettingsSectionGap,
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
