import 'package:flutter/material.dart';

import 'package:cave_pos/core/l10n/app_localizations.dart';

/// A small "Powered by Cave" line with the Cave mark, for under the product
/// logo. The name is `brandShort` ("Cave" / "كهف").
class PoweredByCave extends StatelessWidget {
  const PoweredByCave({super.key});

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final style = Theme.of(context).textTheme.bodySmall?.copyWith(
      color: Theme.of(context).colorScheme.onSurfaceVariant,
    );
    return Row(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(t.tr('poweredBy'), style: style),
        const SizedBox(width: 6),
        Image.asset(
          'assets/images/cave_logo.png',
          width: 16,
          height: 16,
          excludeFromSemantics: true,
        ),
        const SizedBox(width: 4),
        Text(
          t.tr('brandShort'),
          style: style?.copyWith(fontWeight: FontWeight.w600),
        ),
      ],
    );
  }
}
