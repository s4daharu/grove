import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';

class SettingsGroup extends StatelessWidget {
  const SettingsGroup({required this.title, required this.children, super.key});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 8),
            child: Text(
              title.toUpperCase(),
              style: AppText.eyebrow.copyWith(color: theme.grove.inkMuted),
            ),
          ),
        ),
        Material(
          color: theme.appSurface,
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(Radii.md),
            side: BorderSide(color: theme.appLine),
          ),
          child: Column(children: children),
        ),
      ],
    );
  }
}

class SettingsTile extends StatelessWidget {
  const SettingsTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.isLast = false,
    this.accentColor,
    this.trailing,
    super.key,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;
  final bool isLast;
  final Color? accentColor;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final narrowText =
        MediaQuery.textScalerOf(context).scale(14) > 22 &&
        MediaQuery.sizeOf(context).width < 420;
    return Column(
      children: [
        ListTile(
          onTap: onTap,
          tileColor: accentColor == null ? null : theme.grove.dangerSoft,
          leading: narrowText
              ? null
              : Icon(icon, size: 20, color: accentColor ?? theme.grove.brand),
          title: Text(
            title,
            style: theme.textTheme.titleMedium?.copyWith(color: accentColor),
          ),
          subtitle: Text(subtitle),
          trailing: onTap == null
              ? null
              : trailing ??
                    Icon(Icons.chevron_right_rounded, color: theme.appMutedInk),
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 3,
          ),
        ),
        if (!isLast) const Divider(height: 1, indent: 16, endIndent: 16),
      ],
    );
  }
}
