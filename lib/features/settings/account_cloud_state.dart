import 'package:cave_pos/core/l10n/app_localizations.dart';
import 'package:cave_pos/core/services/cloud_sync_service.dart';

/// What the sync status card should say. Ordered by how fundamental the
/// problem is: no account beats no shop beats plan beats no internet.
enum SyncCardKind {
  offlineMode,
  signedInNoShop,
  planLacksSync,
  noInternet,
  uploading,
  synced,
}

SyncCardKind computeSyncCardKind({
  required bool signedIn,
  required bool shopLinked,
  required bool posSyncEnabled,
  required bool online,
  required int pendingCount,
}) {
  if (!signedIn) return SyncCardKind.offlineMode;
  if (!shopLinked) return SyncCardKind.signedInNoShop;
  if (!posSyncEnabled) return SyncCardKind.planLacksSync;
  if (!online) return SyncCardKind.noInternet;
  if (pendingCount > 0) return SyncCardKind.uploading;
  return SyncCardKind.synced;
}

/// "Sync now" only makes sense when a push/pull can actually happen.
bool canSyncNow(SyncCardKind kind) =>
    kind == SyncCardKind.uploading || kind == SyncCardKind.synced;

enum AccountStepState { done, current, todo, locked }

typedef AccountSteps =
    ({
      AccountStepState signIn,
      AccountStepState subscription,
      AccountStepState cloud,
    });

/// The three-step journey. Cloud sync is optional, so it is never "current"
/// before the subscription is sorted out - it just waits as "todo".
AccountSteps computeAccountSteps({
  required bool signedIn,
  required bool hasLicense,
  required bool shopLinked,
}) {
  return (
    signIn: signedIn ? AccountStepState.done : AccountStepState.current,
    subscription:
        !signedIn
            ? AccountStepState.locked
            : hasLicense
            ? AccountStepState.done
            : AccountStepState.current,
    cloud:
        !signedIn
            ? AccountStepState.locked
            : shopLinked
            ? AccountStepState.done
            : hasLicense
            ? AccountStepState.current
            : AccountStepState.todo,
  );
}

/// The step to open by default: the first one that still needs doing.
/// Null when everything is done (nothing to nag about).
int? firstCurrentStep(AccountSteps steps) {
  if (steps.signIn == AccountStepState.current) return 0;
  if (steps.subscription == AccountStepState.current) return 1;
  if (steps.cloud == AccountStepState.current) return 2;
  return null;
}

/// The most recent successful sync of any kind, or null if never synced.
DateTime? latestSync(CloudSyncStatus? s) {
  if (s == null) return null;
  final all =
      [
        s.lastProductSync,
        s.lastCustomerSync,
        s.lastOrderPush,
        s.lastOrderSync,
        s.lastCurrencySync,
        s.lastCategorySync,
        s.lastBrandSync,
      ].whereType<DateTime>();
  if (all.isEmpty) return null;
  return all.reduce((a, b) => a.isAfter(b) ? a : b);
}

String formatSyncAgo(AppLocalizations t, DateTime? when, DateTime now) {
  if (when == null) return t.tr('syncAgoNever');
  final diff = now.difference(when);
  if (diff.inMinutes < 1) return t.tr('syncAgoJustNow');
  if (diff.inMinutes < 60) {
    return t.tr('syncAgoMinutes').replaceAll('{n}', '${diff.inMinutes}');
  }
  if (diff.inHours < 24) {
    return t.tr('syncAgoHours').replaceAll('{n}', '${diff.inHours}');
  }
  return t.tr('syncAgoDays').replaceAll('{n}', '${diff.inDays}');
}
