import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:cave_pos/core/l10n/app_localizations.dart';

/// Where the Cave mark and name lead.
final Uri caveWebsite = Uri.parse('https://www.cave.technology');

/// A small "Powered by Cave" line with the Cave mark, for under the product
/// logo. The mark and the name open cave.technology. The name is `brandShort`
/// ("Cave" / "كهف").
class PoweredByCave extends StatelessWidget {
  const PoweredByCave({super.key});

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final style = Theme.of(context).textTheme.bodySmall?.copyWith(
      color: Theme.of(context).colorScheme.onSurfaceVariant,
    );
    final name = t.tr('brandShort');
    return Row(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(t.tr('poweredBy'), style: style),
        const SizedBox(width: 4),
        Semantics(
          link: true,
          label: name,
          excludeSemantics: true,
          child: InkWell(
            borderRadius: BorderRadius.circular(6),
            onTap:
                () => launchUrl(caveWebsite, mode: LaunchMode.externalApplication),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Image.asset(
                    'assets/images/cave_logo.png',
                    width: 16,
                    height: 16,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    name,
                    style: style?.copyWith(fontWeight: FontWeight.w600),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}
