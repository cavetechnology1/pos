import 'package:flutter/material.dart';
import 'package:cave_pos/app/router.dart';
import 'package:cave_pos/core/l10n/app_localizations.dart';
import 'package:cave_pos/core/services/table_tab_service.dart';
import 'package:cave_pos/features/shared/app_shell.dart';
import 'package:cave_pos/features/sales/pos_screen.dart';

class RestaurantUnavailablePage extends StatelessWidget {
  const RestaurantUnavailablePage({super.key});
  @override
  Widget build(BuildContext context) => AppShell(
    currentRoute: Routes.tables,
    body: Padding(
      padding: const EdgeInsets.all(24),
      child: Text(AppLocalizations.of(context).tr('restaurantSeparate')),
    ),
  );
}

/// Old links/backups may name a table. Retail only admits an existing open bill;
/// it must never silently turn that route into a fresh restaurant tab.
class RetailTableRecoveryPage extends StatefulWidget {
  const RetailTableRecoveryPage({super.key, required this.table});
  final String table;
  @override
  State<RetailTableRecoveryPage> createState() =>
      _RetailTableRecoveryPageState();
}

class _RetailTableRecoveryPageState extends State<RetailTableRecoveryPage> {
  late final Future<bool> _open = _admit();
  Future<bool> _admit() async {
    final service = TableTabService();
    if (!(await service.openTabs()).containsKey(widget.table)) return false;
    await service.load(widget.table, requireAllProducts: true);
    return true;
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<bool>(
    future: _open,
    builder: (context, snapshot) {
      if (snapshot.connectionState != ConnectionState.done) {
        return const Center(child: CircularProgressIndicator());
      }
      if (snapshot.hasError) {
        return AppShell(
          currentRoute: Routes.tables,
          body: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              AppLocalizations.of(context).tr('restaurantRecoveryReview'),
            ),
          ),
        );
      }
      if (snapshot.data != true) {
        return const RestaurantUnavailablePage();
      }
      return PosScreen(table: widget.table);
    },
  );
}
