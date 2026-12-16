import 'package:flutter/material.dart';

import '../../theme/app_tokens.dart';

/// The same selected and neutral surfaces for choices inside work forms.
class GroveFormChoiceChip extends StatelessWidget {
  const GroveFormChoiceChip({
    required this.label,
    required this.selected,
    required this.onSelected,
    this.showCheckmark = true,
    super.key,
  });

  final String label;
  final bool selected;
  final VoidCallback onSelected;
  final bool showCheckmark;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final g = theme.grove;
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => onSelected(),
      showCheckmark: showCheckmark,
      checkmarkColor: g.brand,
      selectedColor: g.brandSoft,
      backgroundColor: g.surface,
      surfaceTintColor: Colors.transparent,
      side: BorderSide(color: selected ? g.brand : theme.colorScheme.outline),
      shape: const StadiumBorder(),
      labelStyle: theme.textTheme.labelLarge?.copyWith(
        color: selected ? g.brand : g.ink,
      ),
      labelPadding: const EdgeInsets.symmetric(horizontal: 4),
      materialTapTargetSize: MaterialTapTargetSize.padded,
    );
  }
}
