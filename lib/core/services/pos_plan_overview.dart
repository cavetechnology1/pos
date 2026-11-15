/// Display-only boundary. A future trusted adapter must authenticate the current
/// installation and verify its server status. These DTOs never grant capabilities
/// or issue/renew entitlements and must not be populated from user-entered claims.
abstract interface class PosPlanOverviewSource {
  Future<PosPlanOverview> loadOverview();
}

class PosPlanDisplay {
  const PosPlanDisplay({
    required this.id,
    required this.nameEn,
    required this.nameAr,
    required this.descriptionEn,
    required this.descriptionAr,
  });
  final String id, nameEn, nameAr, descriptionEn, descriptionAr;
  String name(bool arabic) => arabic ? nameAr : nameEn;
  String description(bool arabic) => arabic ? descriptionAr : descriptionEn;
}

class PosPlanOverview {
  PosPlanOverview({
    required List<PosPlanDisplay> catalog,
    this.activePlanId,
    this.expiresAt,
    this.validUntil,
  }) : catalog = List.unmodifiable(catalog);
  final List<PosPlanDisplay> catalog;

  /// Optional server-verified status, not a client-selected plan.
  final String? activePlanId;
  final DateTime? expiresAt;

  /// Observation freshness, separate from subscription expiry.
  final DateTime? validUntil;

  void validate() {
    if (catalog.length > 100) throw StateError('POS catalog too large');
    final ids = <String>{};
    for (final plan in catalog) {
      if (!RegExp(r'^[A-Za-z0-9:_-]{1,128}$').hasMatch(plan.id) ||
          plan.id == 'free_offline' ||
          plan.nameEn.length > 128 ||
          plan.nameAr.length > 128 ||
          plan.descriptionEn.length > 2000 ||
          plan.descriptionAr.length > 2000 ||
          !ids.add(plan.id) ||
          [
            plan.nameEn,
            plan.nameAr,
            plan.descriptionEn,
            plan.descriptionAr,
          ].any((text) => text.trim().isEmpty)) {
        throw StateError('Invalid POS plan overview');
      }
    }
    if (validUntil != null &&
        expiresAt != null &&
        validUntil!.isAfter(expiresAt!)) {
      throw StateError('Observation exceeds plan expiry');
    }
    if ((activePlanId == null) != (expiresAt == null) ||
        (activePlanId != null && !ids.contains(activePlanId))) {
      throw StateError('Unknown or incomplete POS activation');
    }
  }

  PosPlanDisplay? activeAt(DateTime now) {
    if (validUntil != null && !validUntil!.isAfter(now)) return null;
    if (activePlanId == null || expiresAt == null || !expiresAt!.isAfter(now)) {
      return null;
    }
    for (final plan in catalog) {
      if (plan.id == activePlanId) return plan;
    }
    return null;
  }
}
