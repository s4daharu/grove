import 'package:flutter/material.dart';
import '../../theme/app_text.dart';
import '../../theme/app_tokens.dart';

class StatTile extends StatelessWidget {
  const StatTile({
    required this.value,
    required this.label,
    this.delta,
    super.key,
  });
  final String value, label;
  final int? delta;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(value, style: AppText.numeralM),
      Text(label, style: Theme.of(context).textTheme.bodyMedium),
      if (delta != null) DeltaChip(percent: delta!),
    ],
  );
}

class DeltaChip extends StatelessWidget {
  const DeltaChip({required this.percent, super.key});
  final int percent;
  @override
  Widget build(BuildContext context) {
    final g = Theme.of(context).grove;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: g.brandSoft,
        borderRadius: BorderRadius.circular(Radii.full),
      ),
      child: Text(
        '${percent < 0 ? '▼' : '▲'} ${percent.abs()}%',
        style: AppText.label.copyWith(color: g.brand),
      ),
    );
  }
}
