import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:cave_pos/app/router.dart';
import 'package:cave_pos/core/providers/providers.dart';
import 'package:cave_pos/core/l10n/app_localizations.dart';

class RegistrationCard extends ConsumerWidget {
  const RegistrationCard({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final capacity = ref.watch(localCapacityProvider).valueOrNull;
    if (ref.watch(currentUserProvider)?.role != 'owner' ||
        capacity == null ||
        capacity['products'] == 0) {
      return const SizedBox.shrink();
    }
    final t = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                t.tr('registerUnlimitedTitle'),
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              Text(t.tr('registerUnlimitedBody')),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  FilledButton.icon(
                    icon: const Icon(Icons.person_add_alt),
                    label: Text(t.tr('registerWithCave')),
                    onPressed: () async {
                      var opened = false;
                      try {
                        opened = await launchUrl(
                          Uri.parse('https://shops.cave.technology/register'),
                          mode: LaunchMode.externalApplication,
                        );
                      } catch (_) {}
                      if (!opened && context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(t.tr('registerBrowserFailed')),
                          ),
                        );
                      }
                    },
                  ),
                  OutlinedButton(
                    onPressed:
                        () => Navigator.of(
                          context,
                        ).pushNamed(Routes.settings, arguments: 'account'),
                    child: Text(t.tr('signInCaveOnce')),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
