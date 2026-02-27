import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:cave_pos/core/providers/providers.dart';
import 'package:cave_pos/core/l10n/app_localizations.dart';
import 'package:cave_pos/features/settings/tabs/settings_shared.dart';
import 'package:window_manager/window_manager.dart';

class SettingsThemeTab extends ConsumerWidget {
  const SettingsThemeTab({super.key});

  static const _presetColors = [
    (Color(0xFF3BACB6), 'Teal'),
    (Color(0xFF3B82F6), 'Blue'),
    (Color(0xFF8B5CF6), 'Purple'),
    (Color(0xFF10B981), 'Green'),
    (Color(0xFFF59E0B), 'Amber'),
    (Color(0xFFEF4444), 'Red'),
    (Color(0xFFEC4899), 'Pink'),
    (Color(0xFF6366F1), 'Indigo'),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final currentMode = ref.watch(themeModeProvider);
    final currentColor = ref.watch(themeColorProvider);
    final productImagesEnabledAsync = ref.watch(productImagesEnabledProvider);
    final productImagesEnabled = productImagesEnabledAsync.value ?? true;
    final posImageOnlyAsync = ref.watch(posImageOnlyModeProvider);
    final posImageOnlyMode = posImageOnlyAsync.value ?? false;
    final t = AppLocalizations.of(context);

    final modes = [
      (ThemeMode.light, t.tr('lightMode'), Icons.light_mode),
      (ThemeMode.dark, t.tr('darkMode'), Icons.dark_mode),
      (ThemeMode.system, t.tr('systemMode'), Icons.settings_brightness),
    ];
    final canUseWindowManager =
        Platform.isWindows || Platform.isLinux || Platform.isMacOS;

    return SingleChildScrollView(
      padding: kSettingsPagePadding,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 400),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SettingsSectionCard(
                title: t.tr('appearance'),
                child: Column(
                  children:
                      modes.map((entry) {
                        final (mode, label, icon) = entry;
                        final isSelected = currentMode == mode;
                        return Card(
                          margin: const EdgeInsets.only(bottom: 8),
                          color:
                              isSelected
                                  ? Theme.of(
                                    context,
                                  ).colorScheme.primaryContainer
                                  : null,
                          child: ListTile(
                            leading: Icon(
                              icon,
                              color:
                                  isSelected
                                      ? Theme.of(context).colorScheme.primary
                                      : null,
                            ),
                            title: Text(
                              label,
                              style: TextStyle(
                                fontWeight:
                                    isSelected
                                        ? FontWeight.bold
                                        : FontWeight.normal,
                              ),
                            ),
                            trailing:
                                isSelected
                                    ? Icon(
                                      Icons.check_circle,
                                      color:
                                          Theme.of(context).colorScheme.primary,
                                    )
                                    : null,
                            onTap: () {
                              ref.read(themeModeProvider.notifier).state = mode;
                              final modeStr = switch (mode) {
                                ThemeMode.dark => 'dark',
                                ThemeMode.system => 'system',
                                _ => 'light',
                              };
                              ref
                                  .read(preferencesServiceProvider)
                                  .setString('theme_mode', modeStr);
                            },
                          ),
                        );
                      }).toList(),
                ),
              ),
              kSettingsSectionGap,
              // Accent color swatches
              SettingsSectionCard(
                title: t.tr('themeColor'),
                child: Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: _presetColors.map((entry) {
                    final (color, label) = entry;
                    final isSelected = currentColor.toARGB32() == color.toARGB32();
                    return Tooltip(
                      message: label,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(24),
                        onTap: () async {
                          ref.read(themeColorProvider.notifier).state = color;
                          await ref
                              .read(preferencesServiceProvider)
                              .setString(
                                'theme_seed_color',
                                '${color.toARGB32()}',
                              );
                        },
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            CircleAvatar(
                              radius: 20,
                              backgroundColor: color,
                            ),
                            if (isSelected)
                              const Icon(
                                Icons.check,
                                color: Colors.white,
                                size: 18,
                              ),
                          ],
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ),
              kSettingsSectionGap,
              // Product display mode
              SettingsSectionCard(
                title: t.tr('productDisplayMode'),
                child: DropdownButtonFormField<String>(
                  initialValue: !productImagesEnabled
                      ? 'text'
                      : posImageOnlyMode
                          ? 'image'
                          : 'imageAndText',
                  decoration: const InputDecoration(
                    border: OutlineInputBorder(),
                    contentPadding:
                        EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  ),
                  items: [
                    DropdownMenuItem(
                      value: 'image',
                      child: Text(t.tr('showImage')),
                    ),
                    DropdownMenuItem(
                      value: 'text',
                      child: Text(t.tr('showText')),
                    ),
                    DropdownMenuItem(
                      value: 'imageAndText',
                      child: Text(t.tr('showImageAndText')),
                    ),
                  ],
                  onChanged: (v) async {
                    final prefs = ref.read(preferencesServiceProvider);
                    switch (v) {
                      case 'image':
                        await prefs.setBool('product_images_enabled', true);
                        await prefs.setBool('pos_image_only_mode', true);
                        break;
                      case 'text':
                        await prefs.setBool('product_images_enabled', false);
                        await prefs.setBool('pos_image_only_mode', false);
                        break;
                      case 'imageAndText':
                        await prefs.setBool('product_images_enabled', true);
                        await prefs.setBool('pos_image_only_mode', false);
                        break;
                    }
                    ref.invalidate(productImagesEnabledProvider);
                    ref.invalidate(posImageOnlyModeProvider);
                  },
                ),
              ),
              if (canUseWindowManager) ...[
                kSettingsSectionGap,
                SettingsSectionCard(
                  child: OutlinedButton.icon(
                    onPressed: () async {
                      final isFull = await windowManager.isFullScreen();
                      await windowManager.setFullScreen(!isFull);
                    },
                    icon: const Icon(Icons.fullscreen),
                    label: Text(t.tr('toggleFullscreen')),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
