import 'package:flutter/material.dart';
import '../../theme/app_tokens.dart';

class InlineBanner extends StatelessWidget {
  const InlineBanner({
    required this.message,
    this.error = false,
    this.action,
    super.key,
  });
  final String message;
  final bool error;
  final Widget? action;
  @override
  Widget build(BuildContext context) {
    final g = Theme.of(context).grove;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: error ? g.dangerSoft : g.brandSoft,
        borderRadius: BorderRadius.circular(Radii.md),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            error ? Icons.error_outline_rounded : Icons.info_outline_rounded,
            color: error ? g.danger : g.brand,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              message,
              style: TextStyle(color: error ? g.danger : g.brand),
            ),
          ),
          ?action,
        ],
      ),
    );
  }
}
