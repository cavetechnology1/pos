import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:cave_pos/core/l10n/app_localizations.dart';
import 'package:cave_pos/core/providers/providers.dart';
import 'package:cave_pos/core/services/cloud_sync_service.dart';
import 'package:cave_pos/features/shared/ltr_text.dart';
import 'settings_shared.dart';

/// Account > Your shop. Everything paid (the desktop app, sync, the online
/// store) belongs to a shop, so after signing in the owner picks one of
/// their shops or creates one from this computer's details. Linking a shop
/// only fetches its plan and details - it never starts syncing sales or
/// products (that's Cloud Sync, and needs a plan with sync).
/// Needs the internet; the till keeps working offline either way.
class ShopSection extends ConsumerStatefulWidget {
  const ShopSection({super.key});

  @override
  ConsumerState<ShopSection> createState() => _ShopSectionState();
}

class _ShopSectionState extends ConsumerState<ShopSection> {
  bool _choosing = false;
  bool _busy = false;
  Future<List<CloudSyncShop>>? _shops;

  void _invalidate() {
    ref.invalidate(cloudSyncLinkedShopIdProvider);
    ref.invalidate(cloudSyncLinkedShopNameProvider);
    ref.invalidate(cloudSyncEnabledProvider);
    ref.invalidate(cloudSyncPosSyncEnabledProvider);
    ref.invalidate(cloudSyncSyncStatusProvider);
    ref.invalidate(posLicenseProvider);
    ref.invalidate(licenseStatusProvider);
    ref.invalidate(shopProfileProvider);
    ref.invalidate(shopPaymentsProvider);
  }

  Future<List<CloudSyncShop>> _loadShops() async {
    final r =
        await ref
            .read(cloudSyncServiceProvider)
            .discoverShopsForSignedInAccount();
    // "No shop found" is a normal answer here, not an error.
    return r.shops ?? const [];
  }

  void _startChoosing() => setState(() {
    _choosing = true;
    _shops = _loadShops();
  });

  Future<void> _run(Future<CloudSyncLinkResult> Function() action) async {
    final t = AppLocalizations.of(context);
    setState(() => _busy = true);
    final result = await action();
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (result.success) _choosing = false;
    });
    _invalidate();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          result.success ? t.tr('shopLinkedDone') : (result.error ?? t.tr('error')),
        ),
        backgroundColor:
            result.success ? Colors.green : Theme.of(context).colorScheme.error,
      ),
    );
  }

  Future<void> _use(CloudSyncShop shop) async {
    final t = AppLocalizations.of(context);
    final currentId = await ref.read(cloudSyncServiceProvider).getLinkedShopId();
    final syncing = await ref.read(cloudSyncServiceProvider).isSyncEnabled();
    if (!mounted) return;
    if (currentId != null && currentId != shop.shopId && syncing) {
      final ok = await showDialog<bool>(
        context: context,
        builder:
            (ctx) => AlertDialog(
              title: Text(t.tr('cloudSyncSwitchShop')),
              content: Text(t.tr('shopSwitchStopsSync')),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx, false),
                  child: Text(t.tr('cancel')),
                ),
                FilledButton(
                  onPressed: () => Navigator.pop(ctx, true),
                  child: Text(t.tr('cloudSyncSwitchShop')),
                ),
              ],
            ),
      );
      if (ok != true) return;
    }
    await _run(
      () => ref.read(cloudSyncServiceProvider).linkShop(shop.shopId, shop.name),
    );
  }

  Future<void> _create() async {
    final profile = await ref.read(shopServiceProvider).getProfile();
    if (!mounted) return;
    final details = await showDialog<_ShopDetails>(
      context: context,
      builder:
          (_) => _ShopDetailsDialog(
            titleKey: 'shopCreateTitle',
            initial: _ShopDetails(name: profile.name, phone: profile.phone ?? ''),
          ),
    );
    if (details == null) return;
    await _run(
      () => ref
          .read(cloudSyncServiceProvider)
          .createShop(
            name: details.name,
            nameAr: details.nameAr,
            phone: details.phone,
            baseCurrency: profile.baseCurrency,
          ),
    );
  }

  Future<void> _edit(String currentName) async {
    final t = AppLocalizations.of(context);
    final profile = await ref.read(shopServiceProvider).getProfile();
    if (!mounted) return;
    final details = await showDialog<_ShopDetails>(
      context: context,
      builder:
          (_) => _ShopDetailsDialog(
            titleKey: 'shopEditTitle',
            initial: _ShopDetails(name: currentName, phone: profile.phone ?? ''),
          ),
    );
    if (details == null) return;
    setState(() => _busy = true);
    final r = await ref
        .read(cloudSyncServiceProvider)
        .updateShopDetails(
          name: details.name,
          nameAr: details.nameAr,
          phone: details.phone,
        );
    if (!mounted) return;
    setState(() => _busy = false);
    _invalidate();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(r.success ? t.tr('shopProfileSaved') : (r.error ?? t.tr('error'))),
        backgroundColor:
            r.success ? Colors.green : Theme.of(context).colorScheme.error,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final online = ref.watch(isOnlineProvider).valueOrNull ?? true;
    final shopId = ref.watch(cloudSyncLinkedShopIdProvider).valueOrNull;
    final shopName = ref.watch(cloudSyncLinkedShopNameProvider).valueOrNull;
    final linked = shopId != null && shopId.isNotEmpty;

    Widget body;
    if (!online) {
      body = Text(
        linked
            ? t.tr('shopOfflineLinked').replaceAll('{shop}', shopName ?? '')
            : t.tr('shopOfflineNone'),
      );
    } else if (_busy) {
      body = const LinearProgressIndicator();
    } else if (linked && !_choosing) {
      body = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.storefront_outlined),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  shopName ?? '',
                  style: Theme.of(
                    context,
                  ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              OutlinedButton.icon(
                icon: const Icon(Icons.edit_outlined, size: 16),
                label: Text(t.tr('shopEditDetails')),
                onPressed: () => _edit(shopName ?? ''),
              ),
              TextButton.icon(
                icon: const Icon(Icons.swap_horiz, size: 16),
                label: Text(t.tr('cloudSyncChangeShop')),
                onPressed: _startChoosing,
              ),
            ],
          ),
        ],
      );
    } else if (!_choosing) {
      body = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(t.tr('shopNoneBody')),
          const SizedBox(height: 12),
          FilledButton.icon(
            icon: const Icon(Icons.store_mall_directory_outlined),
            label: Text(t.tr('shopChooseOrCreate')),
            onPressed: _startChoosing,
          ),
        ],
      );
    } else {
      body = FutureBuilder<List<CloudSyncShop>>(
        future: _shops,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const LinearProgressIndicator();
          }
          final shops = snap.data ?? const [];
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (shops.isNotEmpty) ...[
                Text(t.tr('shopYourShops')),
                const SizedBox(height: 6),
                for (final s in shops)
                  Card(
                    child: ListTile(
                      leading: const Icon(Icons.storefront_outlined),
                      title: Text(s.name),
                      trailing: FilledButton.tonal(
                        onPressed: s.shopId == shopId ? null : () => _use(s),
                        child: Text(
                          t.tr(s.shopId == shopId ? 'shopInUse' : 'shopUseThis'),
                        ),
                      ),
                    ),
                  ),
                const SizedBox(height: 8),
              ],
              OutlinedButton.icon(
                icon: const Icon(Icons.add_business_outlined),
                label: Text(t.tr('shopCreateNew')),
                onPressed: _create,
              ),
              TextButton(
                onPressed: () => setState(() => _choosing = false),
                child: Text(t.tr('cancel')),
              ),
            ],
          );
        },
      );
    }

    return SettingsSectionCard(
      title: t.tr('shopSectionTitle'),
      subtitle: t.tr('shopSectionBody'),
      child: body,
    );
  }
}

class _ShopDetails {
  const _ShopDetails({required this.name, this.nameAr, this.phone = ''});
  final String name;
  final String? nameAr;
  final String phone;
}

class _ShopDetailsDialog extends StatefulWidget {
  const _ShopDetailsDialog({required this.titleKey, required this.initial});
  final String titleKey;
  final _ShopDetails initial;

  @override
  State<_ShopDetailsDialog> createState() => _ShopDetailsDialogState();
}

class _ShopDetailsDialogState extends State<_ShopDetailsDialog> {
  late final _name = TextEditingController(text: widget.initial.name);
  late final _nameAr = TextEditingController(text: widget.initial.nameAr ?? '');
  late final _phone = TextEditingController(text: widget.initial.phone);

  @override
  void dispose() {
    _name.dispose();
    _nameAr.dispose();
    _phone.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(t.tr(widget.titleKey)),
      content: SizedBox(
        width: 380,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _name,
              decoration: InputDecoration(labelText: t.tr('shopNameEn')),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _nameAr,
              textDirection: TextDirection.rtl,
              decoration: InputDecoration(labelText: t.tr('shopNameAr')),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _phone,
              keyboardType: TextInputType.phone,
              textDirection: TextDirection.ltr,
              textAlign: ltrValueAlign(context),
              decoration: InputDecoration(labelText: t.tr('phone')),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(t.tr('cancel')),
        ),
        FilledButton(
          onPressed: () {
            if (_name.text.trim().isEmpty) return;
            Navigator.pop(
              context,
              _ShopDetails(
                name: _name.text.trim(),
                nameAr: _nameAr.text.trim().isEmpty ? null : _nameAr.text.trim(),
                phone: _phone.text.trim(),
              ),
            );
          },
          child: Text(t.tr('save')),
        ),
      ],
    );
  }
}
