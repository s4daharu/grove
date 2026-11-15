import 'package:flutter/material.dart';
import '../../theme/app_text.dart';
import '../../theme/app_tokens.dart';

class HeroCard extends StatelessWidget {
  const HeroCard({
    required this.eyebrow,
    required this.numeral,
    this.caption,
    this.trailing,
    this.footer,
    super.key,
  });
  final String eyebrow;
  final Widget numeral;
  final String? caption;
  final Widget? trailing, footer;
  @override
  Widget build(BuildContext context) {
    final g = Theme.of(context).grove;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: g.heroGradient,
        borderRadius: BorderRadius.circular(Radii.lg),
      ),
      child: Padding(
        padding: const EdgeInsets.all(Space.s4),
        child: DefaultTextStyle(
          style: AppText.caption.copyWith(
            color: g.heroMuted,
            fontFamily: 'Inter',
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(eyebrow, style: AppText.eyebrow),
                        const SizedBox(height: Space.s1),
                        DefaultTextStyle(
                          style: AppText.numeralXL.copyWith(
                            color: g.heroText,
                            fontFamily: 'Inter',
                          ),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: numeral,
                          ),
                        ),
                        if (caption != null) Text(caption!),
                      ],
                    ),
                  ),
                  if (trailing != null) ...[
                    const SizedBox(width: Space.s3),
                    trailing!,
                  ],
                ],
              ),
              if (footer != null) ...[
                const SizedBox(height: Space.s2),
                Divider(height: 1, color: g.heroMuted.withValues(alpha: .25)),
                const SizedBox(height: Space.s1),
                footer!,
              ],
            ],
          ),
        ),
      ),
    );
  }
}
