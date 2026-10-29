import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:cave_pos/app/router.dart';
import 'package:cave_pos/core/auth/permissions.dart';
import 'package:cave_pos/core/l10n/app_localizations.dart';
import 'package:cave_pos/core/providers/providers.dart';
import 'package:cave_pos/core/services/cloud_sync_service.dart';
import 'package:cave_pos/core/services/api_route.dart';
import 'package:cave_pos/features/shared/ltr_text.dart';
import 'settings_shared.dart';
import 'package:cave_pos/features/shared/cloud_error.dart';
import 'package:cave_pos/features/shared/skeleton.dart';
import 'package:cave_pos/features/shared/cave_ui.dart';

/// Top of Settings > Shop: whether this computer's one shop is connected to
/// the owner's Cave account. Not connected, the shop lives only here and is
/// edited offline. Connected, it IS the Cave shop (the same one on the web
/// and mobile): its plan decides the license, and it's edited online.
/// Connecting means choosing one of the account's shops or creating one
/// from this computer's details. It never starts syncing sales or products
/// (that's Cloud Sync, and needs a plan with sync).
class ShopConnectionCard extends ConsumerStatefulWidget {
  const ShopConnectionCard({super.key});

  @override
  ConsumerState<ShopConnectionCard> createState() => _ShopConnectionCardState();
}

class _ShopConnectionCardState extends ConsumerState<ShopConnectionCard> {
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
    ref.invalidate(whishSettingsProvider);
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
    CaveToast.show(
      context,
      result.success ? t.tr('shopLinkedDone') : cloudErrorText(t, result.error),
      success: result.success,
    );
  }

  Future<void> _use(CloudSyncShop shop) async {
    final t = AppLocalizations.of(context);
    final service = ref.read(cloudSyncServiceProvider);
    final currentId = await service.getLinkedShopId();
    final syncing = await service.isSyncEnabled();
    if (!mounted) return;
    final ok = await showDialog<bool>(
      context: context,
      builder:
          (ctx) => AlertDialog(
            title: Text(
              t.tr('shopUseThisTitle').replaceAll('{shop}', shop.name),
            ),
            content: Text(
              currentId != null && currentId != shop.shopId && syncing
                  ? '${t.tr('shopUseThisBody')}\n\n${t.tr('shopSwitchStopsSync')}'
                  : t.tr('shopUseThisBody'),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: Text(t.tr('cancel')),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: Text(t.tr('shopUseThis')),
              ),
            ],
          ),
    );
    if (ok != true) return;
    await _run(() => service.linkShop(shop.shopId, shop.name));
  }

  Future<void> _create() async {
    final profile = await ref.read(shopServiceProvider).getProfile();
    Map<String, dynamic>? pending;
    try {
      pending = await ref.read(cloudSyncServiceProvider).pendingShopCreation();
    } catch (error) {
      if (mounted) {
        CaveToast.show(
          context,
          cloudErrorText(AppLocalizations.of(context), error),
          success: false,
        );
      }
      return;
    }
    final draft = pending?['shopData'] as Map?;
    final translations = draft?['translations'] as Map?;
    final en = translations?['en'] as Map?;
    final ar = translations?['ar'] as Map?;
    final currency =
        (draft?['currencyConfig'] as Map?)?['baseCurrency'] as String? ??
        profile.baseCurrency;
    if (!mounted) return;
    final details = await showDialog<_NewShopDetails>(
      context: context,
      builder:
          (_) => _NewShopDialog(
            resuming: pending != null,
            cancelPending:
                () async =>
                    (await ref
                        .read(cloudSyncServiceProvider)
                        .cancelPendingShopCreation())['operationStatus'] ==
                    'cancelled',
            initial: _NewShopDetails(
              name: en?['name'] as String? ?? profile.name,
              nameAr: ar?['name'] as String? ?? profile.nameAr,
              phone: draft?['phoneNumber'] as String? ?? profile.phone ?? '',
              inviteCode: draft?['referredByCode'] as String?,
            ),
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
            baseCurrency: currency,
            inviteCode: details.inviteCode,
          ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final online = ref.watch(isOnlineProvider).valueOrNull ?? true;
    final email = ref.watch(cloudSyncLinkedEmailProvider).valueOrNull;
    final shopId = ref.watch(cloudSyncLinkedShopIdProvider).valueOrNull;
    final signedIn = email != null && email.isNotEmpty;
    final linked = shopId != null && shopId.isNotEmpty;
    // Connecting or switching the Cave shop is the owner's call (the same
    // permission as Account); managers see the status only.
    final canConnect = roleCan(
      ref.watch(currentUserProvider)?.role,
      Permission.manageAccountAndCloud,
    );

    final chip =
        linked
            ? SettingsStatusChip(
              label: t.tr('shopConnected'),
              icon: Icons.cloud_done_outlined,
            )
            : SettingsStatusChip(
              label: t.tr('shopLocalOnly'),
              icon: Icons.computer_outlined,
              positive: false,
            );

    Widget body;
    if (_busy) {
      body = const LinearProgressIndicator();
    } else if (!canConnect) {
      body = Text(t.tr(linked ? 'shopConnectedBody' : 'shopLocalOnlyOwner'));
    } else if (!signedIn) {
      body = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(t.tr('shopLocalOnlyBody')),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            icon: const Icon(Icons.login, size: 18),
            label: Text(t.tr('goToAccount')),
            onPressed:
                () => Navigator.of(
                  context,
                ).pushReplacementNamed(Routes.settings, arguments: 'account'),
          ),
        ],
      );
    } else if (!online) {
      body = SettingsOfflineNote(
        text: t.tr(linked ? 'shopOfflineLinked' : 'shopOfflineNone'),
      );
    } else if (!_choosing) {
      body = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(t.tr(linked ? 'shopConnectedBody' : 'shopNoneBody')),
          const SizedBox(height: 12),
          linked
              ? TextButton.icon(
                icon: const Icon(Icons.swap_horiz, size: 18),
                label: Text(t.tr('cloudSyncChangeShop')),
                onPressed: _startChoosing,
              )
              : FilledButton.icon(
                icon: const Icon(Icons.link, size: 18),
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
            return const SkeletonList(rows: 2);
          }
          final shops = snap.data ?? const [];
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (shops.isNotEmpty) ...[
                Text(
                  t.tr('shopYourShops'),
                  style: Theme.of(context).textTheme.labelLarge,
                ),
                const SizedBox(height: 6),
                for (final s in shops)
                  Card(
                    margin: const EdgeInsets.only(bottom: 6),
                    elevation: 0,
                    color: Theme.of(context).colorScheme.surfaceContainerHighest
                        .withValues(alpha: 0.5),
                    child: ListTile(
                      leading: _ShopLogo(shop: s),
                      title: Text(s.name),
                      trailing:
                          s.shopId == shopId
                              ? SettingsStatusChip(
                                label: t.tr('shopInUse'),
                                icon: Icons.check,
                              )
                              : FilledButton.tonal(
                                onPressed: () => _use(s),
                                child: Text(t.tr('shopUseThis')),
                              ),
                    ),
                  ),
                const SizedBox(height: 8),
              ],
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  OutlinedButton.icon(
                    icon: const Icon(Icons.add_business_outlined, size: 18),
                    label: Text(t.tr('shopCreateNew')),
                    onPressed: _create,
                  ),
                  TextButton(
                    onPressed: () => setState(() => _choosing = false),
                    child: Text(t.tr('cancel')),
                  ),
                ],
              ),
            ],
          );
        },
      );
    }

    return SettingsSectionCard(
      icon: Icons.cloud_outlined,
      title: t.tr('shopConnectionTitle'),
      trailing: chip,
      child: body,
    );
  }
}

class _ShopLogo extends StatelessWidget {
  const _ShopLogo({required this.shop});
  final CloudSyncShop shop;

  @override
  Widget build(BuildContext context) {
    final url = shop.logoUrl?.trim();
    Widget fallback() => ColoredBox(
      color: Theme.of(context).colorScheme.secondaryContainer,
      child: Center(
        child: Text(
          shop.name.trim().characters.take(2).join().toUpperCase(),
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSecondaryContainer,
          ),
        ),
      ),
    );
    return SizedBox(
      width: 44,
      height: 44,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child:
            url == null || url.isEmpty
                ? fallback()
                : Image.network(
                  ApiRoute.image(url),
                  fit: BoxFit.cover,
                  semanticLabel: shop.name,
                  errorBuilder: (_, _, _) => fallback(),
                ),
      ),
    );
  }
}

class _NewShopDetails {
  const _NewShopDetails({
    required this.name,
    this.nameAr,
    this.phone = '',
    this.inviteCode,
  });
  final String name;
  final String? nameAr;
  final String phone;

  /// Another shop's invite code (they earn a free month).
  final String? inviteCode;
}

class _NewShopDialog extends StatefulWidget {
  const _NewShopDialog({
    required this.initial,
    this.resuming = false,
    required this.cancelPending,
  });
  final Future<bool> Function() cancelPending;
  final bool resuming;
  final _NewShopDetails initial;

  @override
  State<_NewShopDialog> createState() => _NewShopDialogState();
}

class _NewShopDialogState extends State<_NewShopDialog> {
  bool _cancelling = false;
  String? _pendingError;
  late final _name = TextEditingController(text: widget.initial.name);
  late final _nameAr = TextEditingController(text: widget.initial.nameAr ?? '');
  late final _phone = TextEditingController(text: widget.initial.phone);
  late final _invite = TextEditingController(
    text: widget.initial.inviteCode ?? '',
  );

  @override
  void dispose() {
    _name.dispose();
    _nameAr.dispose();
    _phone.dispose();
    _invite.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(t.tr('shopCreateTitle')),
      content: SizedBox(
        width: 420,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (_pendingError != null)
              Text(
                _pendingError!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),

            Text(
              t.tr(
                widget.resuming ? 'shopCreationPendingBody' : 'shopCreateBody',
              ),
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 16),
            TextField(
              readOnly: widget.resuming,
              controller: _name,
              autofocus: true,
              decoration: InputDecoration(labelText: t.tr('shopNameEn')),
            ),
            const SizedBox(height: 12),
            TextField(
              readOnly: widget.resuming,
              controller: _nameAr,
              textDirection: TextDirection.rtl,
              decoration: InputDecoration(labelText: t.tr('shopNameAr')),
            ),
            const SizedBox(height: 12),
            TextField(
              readOnly: widget.resuming,
              controller: _phone,
              keyboardType: TextInputType.phone,
              textDirection: TextDirection.ltr,
              textAlign: ltrValueAlign(context),
              decoration: InputDecoration(labelText: t.tr('phone')),
            ),
            const SizedBox(height: 12),
            TextField(
              readOnly: widget.resuming,
              controller: _invite,
              textCapitalization: TextCapitalization.characters,
              textDirection: TextDirection.ltr,
              textAlign: ltrValueAlign(context),
              decoration: InputDecoration(
                labelText: t.tr('inviteCodeLabel'),
                helperText: t.tr('inviteCodeHint'),
                prefixIcon: const Icon(Icons.card_giftcard, size: 18),
              ),
            ),
          ],
        ),
      ),
      actions: [
        if (widget.resuming)
          TextButton(
            onPressed:
                _cancelling
                    ? null
                    : () async {
                      setState(() => _cancelling = true);
                      try {
                        final cancelled = await widget.cancelPending();
                        if (!context.mounted) return;
                        if (cancelled) {
                          Navigator.pop(context);
                          return;
                        }
                        setState(() {
                          _cancelling = false;
                          _pendingError = t.tr('shopCreationAlreadyCompleted');
                        });
                      } catch (error) {
                        if (mounted) {
                          setState(() {
                            _cancelling = false;
                            _pendingError = cloudErrorText(t, error);
                          });
                        }
                      }
                    },
            child: Text(t.tr('shopCreationCancelPending')),
          ),

        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(t.tr('cancel')),
        ),
        FilledButton(
          onPressed:
              _cancelling
                  ? null
                  : () {
                    if (_name.text.trim().isEmpty) return;
                    Navigator.pop(
                      context,
                      _NewShopDetails(
                        name: _name.text.trim(),
                        nameAr:
                            _nameAr.text.trim().isEmpty
                                ? null
                                : _nameAr.text.trim(),
                        phone: _phone.text.trim(),
                        inviteCode:
                            RegExp(
                                  r'^[A-Za-z0-9]{4,12}$',
                                ).hasMatch(_invite.text.trim())
                                ? _invite.text.trim().toUpperCase()
                                : null,
                      ),
                    );
                  },
          child: Text(t.tr('shopCreateNew')),
        ),
      ],
    );
  }
}
