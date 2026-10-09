import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:cave_pos/core/l10n/app_localizations.dart';
import 'package:cave_pos/core/providers/providers.dart';
import 'package:cave_pos/core/services/cloud_sync_service.dart';
import 'package:cave_pos/core/utils/shop_notifications.dart';

IconData _iconOf(String kind) => switch (kind) {
  'orders' => Icons.receipt_long_outlined,
  'stock' => Icons.inventory_2_outlined,
  'billing' => Icons.credit_card_outlined,
  'reviews' => Icons.star_border_rounded,
  'summary' => Icons.summarize_outlined,
  _ => Icons.info_outline,
};

/// The bell beside the user's name: the unread count over it; opens the
/// shop's notifications. Not shown when the till isn't linked to a shop.
class NotificationBell extends ConsumerWidget {
  const NotificationBell({super.key, this.size = 19});
  final double size;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final list = ref.watch(shopNotificationsProvider);
    if (ref.watch(cloudSyncEnabledProvider).valueOrNull != true) {
      return const SizedBox.shrink();
    }
    final t = AppLocalizations.of(context);
    final unread = (list.valueOrNull ?? const []).where((n) => n.isUnread).length;
    return IconButton(
      tooltip: t.tr('notificationsTitle'),
      onPressed:
          () => showDialog<void>(
            context: context,
            builder: (_) => const NotificationsDialog(),
          ),
      icon: Badge(
        isLabelVisible: unread > 0,
        label: Text(unread > 9 ? '9+' : '$unread'),
        child: Icon(
          unread > 0
              ? Icons.notifications_outlined
              : Icons.notifications_none_outlined,
          size: size,
        ),
      ),
    );
  }
}

class NotificationsDialog extends ConsumerWidget {
  const NotificationsDialog({super.key});

  Future<void> _run(WidgetRef ref, Future<void> Function() action) async {
    await action();
    ref.invalidate(shopNotificationsProvider);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);
    final cs = Theme.of(context).colorScheme;
    final arabic = t.isRtl;
    final service = ref.read(cloudSyncServiceProvider);
    final async = ref.watch(shopNotificationsProvider);
    final items = async.valueOrNull ?? const <ShopNotification>[];
    final unread = items.where((n) => n.isUnread).toList();

    return Dialog(
      clipBehavior: Clip.antiAlias,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440, maxHeight: 560),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(20, 12, 8, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      t.tr('notificationsTitle'),
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed:
                        unread.isEmpty
                            ? null
                            : () => _run(
                              ref,
                              () => service.markNotificationsRead(
                                unread.map((n) => n.id),
                              ),
                            ),
                    child: Text(t.tr('notificationsMarkAll')),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close, size: 20),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Flexible(
              child:
                  async.isLoading && items.isEmpty
                      ? const Padding(
                        padding: EdgeInsets.all(32),
                        child: CircularProgressIndicator(),
                      )
                      : items.isEmpty
                      ? Padding(
                        padding: const EdgeInsets.all(32),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.notifications_none_outlined,
                              size: 44,
                              color: cs.outline,
                            ),
                            const SizedBox(height: 10),
                            Text(
                              t.tr('notificationsEmptyTitle'),
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              t.tr('notificationsEmptyText'),
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 13,
                                color: cs.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      )
                      : ListView.separated(
                        shrinkWrap: true,
                        itemCount: items.length,
                        separatorBuilder: (_, __) => const Divider(height: 1),
                        itemBuilder: (context, i) {
                          final n = items[i];
                          return Material(
                            color:
                                n.isUnread
                                    ? cs.primary.withValues(alpha: 0.07)
                                    : Colors.transparent,
                            child: ListTile(
                              leading: CircleAvatar(
                                radius: 17,
                                backgroundColor: cs.primary.withValues(
                                  alpha: 0.12,
                                ),
                                foregroundColor: cs.primary,
                                child: Icon(
                                  _iconOf(notificationKind(n.type)),
                                  size: 19,
                                ),
                              ),
                              title: Text(
                                notificationText(n.title, arabic: arabic),
                                style: TextStyle(
                                  fontWeight:
                                      n.isUnread
                                          ? FontWeight.w700
                                          : FontWeight.w500,
                                ),
                              ),
                              subtitle: Text(
                                '${notificationText(n.body, arabic: arabic)}\n'
                                '${timeAgoLabel(n.createdAt, arabic: arabic)}',
                              ),
                              isThreeLine: true,
                              trailing:
                                  n.isUnread
                                      ? Icon(
                                        Icons.circle,
                                        size: 10,
                                        color: cs.primary,
                                      )
                                      : null,
                              onTap:
                                  n.isUnread
                                      ? () => _run(
                                        ref,
                                        () => service.markNotificationsRead([
                                          n.id,
                                        ]),
                                      )
                                      : null,
                            ),
                          );
                        },
                      ),
            ),
            if (items.isNotEmpty) ...[
              const Divider(height: 1),
              TextButton(
                onPressed:
                    () => _run(
                      ref,
                      () => service.clearNotifications(items.map((n) => n.id)),
                    ),
                child: Text(t.tr('notificationsClear')),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
