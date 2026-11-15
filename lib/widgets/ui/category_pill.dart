import 'package:flutter/material.dart';
import '../../theme/app_tokens.dart';

class CategoryPill extends StatelessWidget {
  const CategoryPill({
    required this.category,
    this.selected = false,
    this.compact = false,
    this.onTap,
    super.key,
  });
  final String category;
  final bool selected, compact;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) {
    final g = Theme.of(context).grove;
    final style = g.category(category);
    if (onTap == null) {
      return Chip(
        avatar: Icon(
          groveCategoryIcon(category),
          size: 18,
          color: selected ? g.onBrandFill : style.ink,
        ),
        label: Text(category),
        backgroundColor: selected ? g.brandFill : style.tint,
        labelStyle: TextStyle(color: selected ? g.onBrandFill : style.ink),
        side: BorderSide.none,
        materialTapTargetSize: MaterialTapTargetSize.padded,
      );
    }
    return ChoiceChip(
      avatar: Icon(
        groveCategoryIcon(category),
        size: 18,
        color: selected ? g.onBrandFill : style.ink,
      ),
      label: Text(category),
      selected: selected,
      showCheckmark: false,
      selectedColor: g.brandFill,
      backgroundColor: style.tint,
      labelStyle: TextStyle(color: selected ? g.onBrandFill : style.ink),
      disabledColor: style.tint,
      side: BorderSide.none,
      onSelected: onTap == null ? null : (_) => onTap!(),
      materialTapTargetSize: MaterialTapTargetSize.padded,
    );
  }
}

class CategoryDot extends StatelessWidget {
  const CategoryDot({required this.category, this.size = 10, super.key});
  final String category;
  final double size;
  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: Theme.of(context).grove.category(category).solid,
    ),
  );
}
