import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';
import 'grove_card.dart';

/// A labelled card of related settings.
class SettingsGroup extends StatelessWidget {
  const SettingsGroup({
    required this.title,
    required this.children,
    this.padding = EdgeInsets.zero,
    super.key,
  });

  final String title;
  final List<Widget> children;

  /// Tiles bring their own padding; other content may need some.
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final g = Theme.of(context).grove;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: Space.s1),
            child: Text(
              title,
              style: AppText.label.copyWith(color: g.inkMuted, fontSize: 14),
            ),
          ),
        ),
        const SizedBox(height: Space.s2),
        GroveCard(
          padding: padding,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: children,
          ),
        ),
      ],
    );
  }
}

class SettingsTile extends StatelessWidget {
  const SettingsTile({
    required this.icon,
    required this.title,
    required this.onTap,
    this.subtitle,
    this.value,
    this.isLast = false,
    this.accentColor,
    this.trailing,
    super.key,
  }) : assert(value == null || trailing == null);

  final IconData icon;
  final String title;
  final String? subtitle;
  final String? value;
  final VoidCallback? onTap;
  final bool isLast;
  final Color? accentColor;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final g = theme.grove;
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact =
            constraints.maxWidth <
            275 * MediaQuery.textScalerOf(context).scale(14) / 14;
        final current = value == null
            ? null
            : Text(
                value!,
                style: AppText.label.copyWith(
                  fontSize: 14,
                  color: g.inkMuted,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              );
        final accessory =
            trailing ??
            (onTap != null
                ? Icon(Icons.chevron_right_rounded, size: 20, color: g.inkMuted)
                : null);
        return Column(
          children: [
            ListTile(
              onTap: onTap,
              tileColor: accentColor == null ? null : g.dangerSoft,
              leading: compact
                  ? null
                  : Icon(icon, size: 22, color: accentColor ?? g.brand),
              minLeadingWidth: 28,
              horizontalTitleGap: Space.s3,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: Space.s4,
                vertical: 2,
              ),
              title: Text(
                title,
                style: theme.textTheme.titleMedium?.copyWith(
                  color: accentColor ?? g.ink,
                  fontWeight: FontWeight.w600,
                ),
              ),
              subtitle: subtitle != null || (compact && current != null)
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (subtitle != null)
                          Text(subtitle!, style: theme.textTheme.bodyMedium),
                        if (compact && current != null) current,
                      ],
                    )
                  : null,
              trailing: !compact && current != null
                  ? Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [current, ?accessory],
                    )
                  : accessory,
            ),
            if (!isLast) Divider(height: 1, indent: compact ? Space.s4 : 56),
          ],
        );
      },
    );
  }
}
