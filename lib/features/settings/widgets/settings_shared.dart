import 'package:flutter/material.dart';

const kSettingsPagePadding = EdgeInsets.all(24);
const kSettingsSectionGap = SizedBox(height: 16);

class SettingsSectionCard extends StatelessWidget {
  const SettingsSectionCard({
    super.key,
    required this.child,
    this.title,
    this.subtitle,
  });

  final Widget child;
  final String? title;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (title != null) ...[
              Text(
                title!,
                style: Theme.of(
                  context,
                ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
              ),
              if (subtitle != null) ...[
                const SizedBox(height: 4),
                Text(subtitle!, style: Theme.of(context).textTheme.bodySmall),
              ],
              const SizedBox(height: 12),
            ],
            child,
          ],
        ),
      ),
    );
  }
}

/// A settings page is normally its own scrolling, centered, padded page.
/// When [embedded] (shown inside another page, like the Account & Cloud
/// steps) it returns just the content so the host controls scrolling/width.
Widget settingsTabBody({
  required bool embedded,
  required Widget child,
  double maxWidth = 500,
}) {
  if (embedded) return child;
  return SingleChildScrollView(
    padding: kSettingsPagePadding,
    child: Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: child,
      ),
    ),
  );
}
