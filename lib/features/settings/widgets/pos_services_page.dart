import '../../../core/services/cloud_paid_management.dart';
import '../../../core/services/cloud_paid_runtime.dart'
    show CloudPaidCapability;
import '../../../core/services/cloud_paid_authority.dart';
import '../../../core/services/cloud_paid_delivery.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:cave_pos/core/services/pos_plan_overview.dart';
import 'package:cave_pos/core/l10n/app_localizations.dart';
import 'settings_shared.dart';
import 'cloud_commercial_status_card.dart';
import 'cloud_plan_journey_card.dart';
import 'cloud_accounts_connection_card.dart';
import 'cloud_workspace_card.dart';
import '../../../core/services/cloud_workspace_access.dart';
import '../../../core/services/cloud_product_access.dart';
import '../../../core/services/cloud_plan_journey.dart';

/// Honest availability page; no dead login or purchase buttons. The legacy
/// Shops account/subscription screens must not be used for independent POS.
class PosServicesPage extends StatefulWidget {
  const PosServicesPage({
    super.key,
    this.source,
    this.now,
    this.cloudAccess,
    this.cloudWorkspace,
    this.openCloudCheckout,
    this.cloudJourney,
    this.cloudSessionGeneration,
    this.preserveCloudSession = false,
    this.paidAuthority,
    this.paidDelivery,
    this.employeeCount,
    this.paidContextCurrent,
    this.paidContextKey,
    this.employeeActivationSupport,
    this.paidManagement,
  });
  final CloudProductAccess? cloudAccess;
  final CloudWorkspaceAccess? cloudWorkspace;
  final Future<bool> Function(Uri)? openCloudCheckout;
  final CloudPlanJourney? cloudJourney;
  final Object? cloudSessionGeneration;
  final bool preserveCloudSession;
  final CloudPaidAuthority? paidAuthority;
  final CloudPaidDelivery? paidDelivery;
  final Future<int> Function()? employeeCount;
  final bool Function()? paidContextCurrent;
  final Object? paidContextKey;
  final Future<CloudPaidCapability> Function()? employeeActivationSupport;
  final CloudPaidManagement? paidManagement;
  final PosPlanOverviewSource? source;
  final DateTime Function()? now;

  @override
  State<PosServicesPage> createState() => _PosServicesPageState();
}

class _PosServicesPageState extends State<PosServicesPage> {
  DateTime _now() => widget.now?.call() ?? DateTime.now();
  PosPlanOverview? _overview;
  bool _loading = false;
  bool _failed = false;
  int _generation = 0;
  Timer? _expiry;

  @override
  void initState() {
    super.initState();
    if (widget.source != null) _load();
  }

  @override
  void didUpdateWidget(covariant PosServicesPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.source != widget.source) {
      _generation++;
      _expiry?.cancel();
      _overview = null;
      _failed = false;
      _loading = false;
      if (widget.source != null) _load();
    }
  }

  @override
  void dispose() {
    _generation++;
    _expiry?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    final source = widget.source;
    if (source == null || _loading) return;
    final generation = ++_generation;
    _expiry?.cancel();
    setState(() {
      _loading = true;
      _failed = false;
      _overview = null;
    });
    try {
      final overview = await source.loadOverview().timeout(
        const Duration(seconds: 15),
      );
      overview.validate();
      if (overview.validUntil != null &&
          !overview.validUntil!.isAfter(_now())) {
        throw StateError('pos_online_not_available');
      }
      if (!mounted || generation != _generation) return;
      setState(() {
        _overview = overview;
        _loading = false;
      });
      var expiry = overview.validUntil ?? overview.expiresAt;
      if (overview.expiresAt != null &&
          (expiry == null || overview.expiresAt!.isBefore(expiry))) {
        expiry = overview.expiresAt;
      }
      if (expiry != null && expiry.isAfter(_now())) {
        _expiry = Timer(expiry.difference(_now()), () {
          if (mounted && generation == _generation) {
            setState(() {
              if (overview.validUntil != null &&
                  !overview.validUntil!.isAfter(_now())) {
                _overview = null;
                _failed = true;
              }
            });
          }
        });
      }
    } catch (_) {
      if (!mounted || generation != _generation) return;
      setState(() {
        _loading = false;
        _failed = true;
        _overview = null;
      });
    }
  }

  String _text(String en, String ar) =>
      AppLocalizations.of(context).isRtl ? ar : en;

  Widget _plans(BuildContext context) {
    final t = AppLocalizations.of(context);
    final overview = _overview;
    final active = overview?.activeAt(_now());
    final String status;
    if (widget.source == null) {
      status =
          widget.cloudWorkspace != null
              ? _text(
                'Free offline essentials are always available. Review optional online plans below.',
                'الوظائف الأساسية المجانية دون اتصال متاحة دائماً. راجع الخطط الاختيارية عبر الإنترنت أدناه.',
              )
              : t.tr('posPlansPending');
    } else if (_loading) {
      status = _text('Checking activation…', 'جارٍ التحقق من التفعيل…');
    } else if (_failed) {
      status = _text(
        'Activation could not be checked. Free offline use is still available.',
        'تعذر التحقق من التفعيل. يبقى الاستخدام المجاني دون اتصال متاحاً.',
      );
    } else if (active != null) {
      final expiry = MaterialLocalizations.of(
        context,
      ).formatFullDate(overview!.expiresAt!.toLocal());
      status = _text(
        'Active plan: ${active.name(false)}. Valid until $expiry.',
        'الخطة النشطة: ${active.name(true)}. صالحة حتى $expiry.',
      );
    } else {
      status = _text(
        'Free offline use. No current online activation.',
        'استخدام مجاني دون اتصال. لا يوجد تفعيل حالي عبر الإنترنت.',
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _section(
          context,
          Icons.workspace_premium_outlined,
          t.tr('posPlansTitle'),
          status,
        ),
        if (widget.source != null) ...[
          const SizedBox(height: 12),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: FilledButton.icon(
              onPressed: _loading ? null : _load,
              icon: const Icon(Icons.refresh),
              label: Text(_text('Check activation', 'التحقق من التفعيل')),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            _text(
              'Status check only. This does not buy, activate or renew a plan.',
              'للتحقق من الحالة فقط. لا يشتري هذا الإجراء أي خطة أو يفعّلها أو يجددها.',
            ),
          ),
        ],
        if (overview != null && overview.catalog.isEmpty) ...[
          const SizedBox(height: 16),
          Text(
            _text(
              'No online plans are available from this service.',
              'لا توجد خطط عبر الإنترنت متاحة من هذه الخدمة.',
            ),
          ),
        ],
        for (final plan in overview?.catalog ?? <PosPlanDisplay>[]) ...[
          const SizedBox(height: 16),
          _section(
            context,
            Icons.list_alt_outlined,
            plan.name(t.isRtl),
            plan.description(t.isRtl),
          ),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return SingleChildScrollView(
      padding: kSettingsPagePadding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _section(
            context,
            Icons.computer_outlined,
            t.tr('posOfflineTitle'),
            t.tr('posOfflineBody'),
          ),
          const SizedBox(height: 16),
          _section(
            context,
            Icons.account_circle_outlined,
            t.tr('caveAccount'),
            widget.cloudWorkspace != null
                ? _text(
                  'Connect Cave Accounts to review your organizations, online subscriptions and payments. Free offline use remains independent.',
                  'اربط حسابات كهف لمراجعة مؤسساتك واشتراكاتك ومدفوعاتك عبر الإنترنت. يبقى الاستخدام المجاني دون اتصال مستقلاً.',
                )
                : widget.source == null
                ? t.tr('posAccountsPending')
                : _text(
                  'Your identity and profile are managed by Cave Accounts. This page only checks plan status.',
                  'تُدار هويتك وملفك الشخصي في حسابات كهف. تتحقق هذه الصفحة من حالة الخطة فقط.',
                ),
          ),
          const SizedBox(height: 16),
          _plans(context),
          const SizedBox(height: 16),
          if (widget.cloudWorkspace == null) ...[
            const CloudCommercialStatusCard(),
            const SizedBox(height: 16),
          ],
          if (widget.cloudJourney == null)
            widget.cloudWorkspace != null
                ? CloudWorkspaceCard(
                  access: widget.cloudWorkspace!,
                  paidAuthority: widget.paidAuthority,
                  paidDelivery: widget.paidDelivery,
                  employeeCount: widget.employeeCount,
                  paidContextCurrent: widget.paidContextCurrent,
                  paidContextKey: widget.paidContextKey,
                  employeeActivationSupport: widget.employeeActivationSupport,
                  paidManagement: widget.paidManagement,
                  cancelOnDispose: !widget.preserveCloudSession,
                  openCheckout: widget.openCloudCheckout,
                )
                : CloudAccountsConnectionCard(access: widget.cloudAccess)
          else
            CloudPlanJourneyCard(
              journey: widget.cloudJourney,
              sessionGeneration: widget.cloudSessionGeneration,
            ),
        ],
      ),
    );
  }

  Widget _section(
    BuildContext context,
    IconData icon,
    String title,
    String body,
  ) {
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    title,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(body),
          ],
        ),
      ),
    );
  }
}
