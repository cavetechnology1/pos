import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:cave_pos/core/models/entities.dart';
import 'package:cave_pos/core/providers/providers.dart';
import 'package:cave_pos/core/l10n/app_localizations.dart';
import 'settings_shared.dart';

class CurrencyTab extends ConsumerStatefulWidget {
  const CurrencyTab({super.key});

  @override
  ConsumerState<CurrencyTab> createState() => _CurrencyTabState();
}

class _CurrencyTabState extends ConsumerState<CurrencyTab> {
  // A zero or negative rate would make every converted amount in that
  // currency silently show as 0.00 (or flip sign) everywhere - never a
  // legitimate exchange rate, so it falls back to 1.0 exactly like an
  // unparseable value already does.
  double _positiveRate(String text) {
    final parsed = double.tryParse(text);
    return (parsed == null || parsed <= 0) ? 1.0 : parsed;
  }

  Future<void> _deleteCurrency(
    CurrencyEntity currency,
    String baseCurrency,
    AppLocalizations t,
  ) async {
    if (currency.code == baseCurrency) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(t.tr('cannotDeleteBaseCurrency')),
          backgroundColor: Theme.of(context).colorScheme.error,
        ),
      );
      return;
    }

    final usedByPastOrders = await ref
        .read(currencyServiceProvider)
        .isUsedByPastOrders(currency.code);
    if (!mounted) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder:
          (ctx) => AlertDialog(
            title: Text(t.tr('deleteCurrencyTitle')),
            content: Text(
              (usedByPastOrders
                      ? t.tr('deleteCurrencyWarningUsed')
                      : t.tr('deleteCurrencyWarning'))
                  .replaceAll('{code}', currency.code),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: Text(t.tr('cancel')),
              ),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: Theme.of(context).colorScheme.error,
                ),
                onPressed: () => Navigator.pop(ctx, true),
                child: Text(t.tr('delete')),
              ),
            ],
          ),
    );
    if (confirmed != true || !mounted) return;

    try {
      await ref.read(currencyServiceProvider).delete(currency.code);
      ref.invalidate(currencyListProvider);
    } catch (e) {
      // products.currency_code has a foreign key on this table - SQLite
      // refuses the delete rather than leaving a product pointing at a
      // currency that no longer exists. Surface that as a plain message
      // instead of a raw database exception.
      if (!mounted) return;
      final inUse = '$e'.toLowerCase().contains('foreign key');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            inUse ? t.tr('currencyInUseCannotDelete') : '${t.tr('error')}: $e',
          ),
          backgroundColor: Theme.of(context).colorScheme.error,
        ),
      );
    }
  }

  void _showAddDialog() {
    final codeCtrl = TextEditingController();
    final nameCtrl = TextEditingController();
    final nameArCtrl = TextEditingController();
    final symbolCtrl = TextEditingController();
    final rateCtrl = TextEditingController(text: '1.0');
    final decimalPlacesCtrl = TextEditingController(text: '2');
    var symbolPosition = 'before';
    final t = AppLocalizations.of(context);

    showDialog(
      context: context,
      builder:
          (ctx) => StatefulBuilder(
            builder:
                (ctx, setDialogState) => AlertDialog(
                  title: Text(t.tr('addCurrency')),
                  content: SizedBox(
                    width: 360,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        TextField(
                          controller: codeCtrl,
                          decoration: InputDecoration(
                            labelText: t.tr('currencyCode'),
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextField(
                          controller: nameCtrl,
                          decoration: InputDecoration(
                            labelText: t.tr('currencyName'),
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextField(
                          controller: nameArCtrl,
                          decoration: InputDecoration(
                            labelText: t.tr('currencyNameAr'),
                          ),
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
                          decoration: InputDecoration(
                            labelText: t.tr('rateToBase'),
                          ),
                          keyboardType: TextInputType.number,
                        ),
                        const SizedBox(height: 8),
                        TextField(
                          controller: decimalPlacesCtrl,
                          decoration: InputDecoration(
                            labelText: t.tr('decimalPlaces'),
                          ),
                          keyboardType: TextInputType.number,
                        ),
                        const SizedBox(height: 8),
                        DropdownButtonFormField<String>(
                          initialValue: symbolPosition,
                          decoration: InputDecoration(
                            labelText: t.tr('symbolPosition'),
                          ),
                          items: [
                            DropdownMenuItem(
                              value: 'before',
                              child: Text(t.tr('symbolBeforeAmount')),
                            ),
                            DropdownMenuItem(
                              value: 'after',
                              child: Text(t.tr('symbolAfterAmount')),
                            ),
                          ],
                          onChanged: (v) => setDialogState(
                            () => symbolPosition = v ?? 'before',
                          ),
                        ),
                      ],
                    ),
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
                          nameAr: nameArCtrl.text.trim().isEmpty
                              ? null
                              : nameArCtrl.text.trim(),
                          symbol: symbolCtrl.text.trim(),
                          rateToBase: _positiveRate(rateCtrl.text),
                          decimalPlaces:
                              int.tryParse(decimalPlacesCtrl.text) ?? 2,
                          symbolPosition: symbolPosition,
                          syncStatus: 'pending',
                        );
                        await ref.read(currencyServiceProvider).upsert(c);
                        ref.invalidate(currencyListProvider);
                        if (ctx.mounted) Navigator.pop(ctx);
                      },
                      child: Text(t.tr('save')),
                    ),
                  ],
                ),
          ),
    );
  }

  void _showEditDialog(CurrencyEntity currency) {
    final nameCtrl = TextEditingController(text: currency.name);
    final nameArCtrl = TextEditingController(text: currency.nameAr ?? '');
    final symbolCtrl = TextEditingController(text: currency.symbol);
    final rateCtrl = TextEditingController(
      text: currency.rateToBase.toString(),
    );
    final decimalPlacesCtrl = TextEditingController(
      text: '${currency.decimalPlaces}',
    );
    var symbolPosition = currency.symbolPosition;
    final t = AppLocalizations.of(context);

    showDialog(
      context: context,
      builder:
          (ctx) => StatefulBuilder(
            builder:
                (ctx, setDialogState) => AlertDialog(
                  title: Text(t.tr('editCurrency')),
                  content: SizedBox(
                    width: 360,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        TextField(
                          readOnly: true,
                          controller: TextEditingController(
                            text: currency.code,
                          ),
                          decoration: InputDecoration(
                            labelText: t.tr('currencyCode'),
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextField(
                          controller: nameCtrl,
                          decoration: InputDecoration(
                            labelText: t.tr('currencyName'),
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextField(
                          controller: nameArCtrl,
                          decoration: InputDecoration(
                            labelText: t.tr('currencyNameAr'),
                          ),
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
                          decoration: InputDecoration(
                            labelText: t.tr('rateToBase'),
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextField(
                          controller: decimalPlacesCtrl,
                          keyboardType: TextInputType.number,
                          decoration: InputDecoration(
                            labelText: t.tr('decimalPlaces'),
                          ),
                        ),
                        const SizedBox(height: 8),
                        DropdownButtonFormField<String>(
                          initialValue: symbolPosition,
                          decoration: InputDecoration(
                            labelText: t.tr('symbolPosition'),
                          ),
                          items: [
                            DropdownMenuItem(
                              value: 'before',
                              child: Text(t.tr('symbolBeforeAmount')),
                            ),
                            DropdownMenuItem(
                              value: 'after',
                              child: Text(t.tr('symbolAfterAmount')),
                            ),
                          ],
                          onChanged: (v) => setDialogState(
                            () => symbolPosition = v ?? 'before',
                          ),
                        ),
                      ],
                    ),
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
                          nameAr: nameArCtrl.text.trim().isEmpty
                              ? null
                              : nameArCtrl.text.trim(),
                          symbol: symbolCtrl.text.trim(),
                          rateToBase: _positiveRate(rateCtrl.text),
                          decimalPlaces:
                              int.tryParse(decimalPlacesCtrl.text) ?? 2,
                          symbolPosition: symbolPosition,
                          isBase: currency.isBase,
                          syncStatus: 'pending',
                        );
                        await ref
                            .read(currencyServiceProvider)
                            .upsert(updated);
                        ref.invalidate(currencyListProvider);
                        if (ctx.mounted) Navigator.pop(ctx);
                      },
                      child: Text(t.tr('save')),
                    ),
                  ],
                ),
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
                    // Every stored price/total in this app is a bare
                    // number understood to be "in the base currency" -
                    // products, order totals, due amounts, none of them
                    // get retroactively converted when this changes. A
                    // shop with existing data switching base currency
                    // would silently misprice every product and
                    // misreport every past sale from that moment on, so
                    // this needs an explicit, informed confirmation
                    // rather than a plain dropdown pick.
                    final confirmed = await showDialog<bool>(
                      context: context,
                      builder:
                          (ctx) => AlertDialog(
                            title: Text(t.tr('changeBaseCurrencyTitle')),
                            content: Text(
                              t
                                  .tr('changeBaseCurrencyWarning')
                                  .replaceAll('{from}', baseCurrency)
                                  .replaceAll('{to}', v),
                            ),
                            actions: [
                              TextButton(
                                onPressed: () => Navigator.pop(ctx, false),
                                child: Text(t.tr('cancel')),
                              ),
                              FilledButton(
                                style: FilledButton.styleFrom(
                                  backgroundColor:
                                      Theme.of(context).colorScheme.error,
                                ),
                                onPressed: () => Navigator.pop(ctx, true),
                                child: Text(t.tr('changeBaseCurrencyConfirm')),
                              ),
                            ],
                          ),
                    );
                    if (confirmed != true) return;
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
                          onPressed: () => _deleteCurrency(c, baseCurrency, t),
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
