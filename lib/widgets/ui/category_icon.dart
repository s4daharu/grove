import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';

/// The category's icon on its tint. It leads every entry row.
class CategoryIcon extends StatelessWidget {
  const CategoryIcon(this.category, {this.size = 40, super.key});

  final String category;
  final double size;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).grove.category(category);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: style.tint,
        borderRadius: BorderRadius.circular(size * .3),
      ),
      child: Icon(
        groveCategoryIcon(category),
        size: size * .5,
        color: style.ink,
      ),
    );
  }
}
