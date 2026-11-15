import 'package:flutter/material.dart';
import '../../theme/app_tokens.dart';

class ActionTile extends StatelessWidget {
  const ActionTile({
    required this.icon,
    required this.title,
    this.subtitle,
    this.trailing,
    this.onTap,
    this.destructive = false,
    super.key,
  });
  final IconData icon;
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool destructive;
  @override
  Widget build(BuildContext context) {
    final g = Theme.of(context).grove;
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
      leading: Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(
          color: destructive ? g.dangerSoft : g.brandSoft,
          borderRadius: BorderRadius.circular(Radii.sm),
        ),
        child: Icon(icon, color: destructive ? g.danger : g.brand, size: 20),
      ),
      title: Text(
        title,
        style: TextStyle(color: destructive ? g.danger : g.ink),
      ),
      subtitle: subtitle == null ? null : Text(subtitle!),
      trailing: trailing,
      onTap: onTap,
    );
  }
}
