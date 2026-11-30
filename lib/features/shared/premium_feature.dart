import 'package:cave_pos/core/services/pos_product_boundary.dart';
import 'package:cave_pos/core/services/cloud_paid_lease_v3.dart';
import 'package:flutter/material.dart';
import 'package:cave_pos/core/cloud/pos_online.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:cave_pos/app/router.dart';
import 'package:cave_pos/core/providers/providers.dart';
import 'package:cave_pos/core/l10n/app_localizations.dart';
import 'app_shell.dart';

class PremiumFeature extends ConsumerWidget {
  const PremiumFeature({
    super.key,
    required this.feature,
    required this.child,
    this.route,
  });
  final String feature;
  final Widget child;
  final String? route;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);
    if (ref.watch(premiumFeatureAvailableProvider(feature))) return child;
    final onlinePlan =
        PosOnline.enabled && PosOnline.planFeatures.contains(feature);
    final showOfflinePlan =
        onlinePlan ||
        ref.watch(cloudCustomerLocalPlansProvider) &&
            (feature == cloudFullOfflineCapability ||
                feature == 'CUSTOMER_DISPLAY');
    final card = Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: Card(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.workspace_premium_outlined,
                  size: 48,
                  color: Theme.of(context).colorScheme.primary,
                ),
                const SizedBox(height: 12),
                Text(
                  t.tr(
                    onlinePlan
                        ? 'ppToolTitle'
                        : showOfflinePlan
                        ? 'offlineProRequiredTitle'
                        : PosProductBoundary.legacyShopsEnabled
                        ? 'premiumTitle'
                        : 'independentFeatureUnavailableTitle',
                  ),
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 8),
                Text(
                  t.tr(
                    onlinePlan
                        ? 'ppToolBody'
                        : showOfflinePlan
                        ? 'offlineProRequiredBody'
                        : !PosProductBoundary.legacyShopsEnabled
                        ? 'independentFeatureUnavailableBody'
                        : feature == 'TABLE_ORDERING'
                        ? 'premiumRestaurantBody'
                        : feature == 'CUSTOMER_DISPLAY'
                        ? 'premiumCustomerDisplayBody'
                        : feature == 'THEME_COLORS'
                        ? 'shopThemeColorNeedsPlan'
                        : 'premiumCloudBody',
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 20),
                if ((showOfflinePlan ||
                        PosProductBoundary.legacyShopsEnabled) &&
                    ref.watch(currentUserProvider)?.role == 'owner')
                  FilledButton(
                    onPressed:
                        () => Navigator.of(context).pushNamed(
                          Routes.settings,
                          arguments:
                              showOfflinePlan ? 'posServices' : 'subscription',
                        ),
                    child: Text(
                      t.tr(onlinePlan ? 'ppSeePlans' : 'premiumViewPlans'),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
    return route == null
        ? Padding(padding: const EdgeInsets.all(24), child: card)
        : AppShell(currentRoute: route!, body: card);
  }
}
