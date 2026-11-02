import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'shop_creation.dart';

String shopLegalMessageKey(Object error) {
  switch (shopCreationErrorCode(error)) {
    case 'LEGAL_PUBLICATION_PENDING':
      return 'shop_legal_pending';
    case 'LEGAL_VERSION_CHANGED':
      return 'shop_legal_changed';
    case 'LEGAL_AGREEMENT_REQUIRED':
      return 'shop_legal_required';
    case 'SHOP_CREATION_UPGRADE_REQUIRED':
      return 'shop_legal_upgrade';
    case 'SHOP_STORAGE_UNAVAILABLE':
      return 'shop_legal_storage';
    case 'SHOP_REQUEST_CANCELLED':
      return 'shop_legal_cancelled';
    case 'SHOP_OPERATION_REVIEW_REQUIRED':
      return 'shop_legal_review';
    case 'SHOP_LIMIT_REACHED':
    case 'SHOP_QUOTA_REVIEW_REQUIRED':
      return 'shop_legal_quota';
    case 'SIGN_IN_REQUIRED':
    case 'ACCOUNT_CHANGED':
    case 'OWNER_MISMATCH':
    case 'OWNER_ACCOUNT_REQUIRED':
    case 'VERIFIED_OWNER_REQUIRED':
    case 'CENTRAL_SIGN_IN_REQUIRED':
      return 'shop_legal_account';
    default:
      return 'shop_legal_uncertain';
  }
}

/// Explicit agreement only for the displayed actor, release and locale. Links
/// are fixed canonical Cave URLs; remote metadata cannot choose another host.
class ShopLegalAgreement extends StatefulWidget {
  const ShopLegalAgreement({
    super.key,
    required this.notice,
    required this.locale,
    required this.text,
    required this.onChanged,
    this.busy = false,
    this.error,
    this.openLink,
  });
  final ShopLegalNotice? notice;
  final String locale;
  final String Function(String) text;
  final ValueChanged<ShopCreationConsent?> onChanged;
  final bool busy;
  final Object? error;
  final Future<bool> Function(Uri)? openLink;
  @override
  State<ShopLegalAgreement> createState() => _ShopLegalAgreementState();
}

class _ShopLegalAgreementState extends State<ShopLegalAgreement>
    with AutomaticKeepAliveClientMixin<ShopLegalAgreement> {
  @override
  bool get wantKeepAlive => true;
  bool _terms = false, _privacy = false, _linkFailed = false;
  String _context(ShopLegalAgreement w) =>
      '${w.notice?.contextKey}:${w.locale}';
  @override
  void didUpdateWidget(covariant ShopLegalAgreement oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_context(oldWidget) != _context(widget)) {
      _terms = _privacy = false;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) widget.onChanged(null);
      });
    }
  }

  void _changed() {
    final notice = widget.notice;
    widget.onChanged(
      notice?.available == true && _terms && _privacy
          ? notice!.consent(
            locale: widget.locale,
            terms: _terms,
            privacy: _privacy,
          )
          : null,
    );
  }

  Future<void> _open(String kind) async {
    var ok = false;
    try {
      ok =
          await (widget.openLink?.call(shopLegalLink(kind, widget.locale)) ??
              launchUrl(
                shopLegalLink(kind, widget.locale),
                mode: LaunchMode.externalApplication,
              ));
    } catch (_) {
      /* readable inline recovery below */
    }
    if (mounted) setState(() => _linkFailed = !ok);
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final t = widget.text, notice = widget.notice;
    return Semantics(
      container: true,
      label: t('shop_legal_title'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            t('shop_legal_title'),
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              for (final kind in shopLegalKinds)
                TextButton(
                  onPressed: widget.busy ? null : () => _open(kind),
                  child: Text(
                    t('shop_legal_${kind}_title'),
                    style: const TextStyle(
                      decoration: TextDecoration.underline,
                    ),
                  ),
                ),
            ],
          ),
          if (notice != null)
            Directionality(
              textDirection: TextDirection.ltr,
              child: Text(
                '${t('shop_legal_versions')}: ${notice.versions.values.join(' · ')}',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
          if (notice == null && widget.error == null)
            const Padding(
              padding: EdgeInsets.all(12),
              child: LinearProgressIndicator(),
            ),
          if (notice?.available == false || widget.error != null)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Semantics(
                liveRegion: true,
                child: Text(
                  t(
                    widget.error == null
                        ? 'shop_legal_pending'
                        : shopLegalMessageKey(widget.error!),
                  ),
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
            ),
          CheckboxListTile(
            key: const ValueKey('shop-terms-agreement'),
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            value: _terms,
            onChanged:
                widget.busy
                    ? null
                    : (value) {
                      setState(() => _terms = value == true);
                      _changed();
                    },
            title: Text(t('shop_legal_terms')),
          ),
          CheckboxListTile(
            key: const ValueKey('shop-privacy-acknowledgment'),
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            value: _privacy,
            onChanged:
                widget.busy
                    ? null
                    : (value) {
                      setState(() => _privacy = value == true);
                      _changed();
                    },
            title: Text(t('shop_legal_privacy')),
          ),
          Text(
            t('shop_legal_scope'),
            style: Theme.of(context).textTheme.bodySmall,
          ),
          if (_linkFailed)
            Semantics(
              liveRegion: true,
              child: Text(t('shop_legal_link_failed')),
            ),
        ],
      ),
    );
  }
}
