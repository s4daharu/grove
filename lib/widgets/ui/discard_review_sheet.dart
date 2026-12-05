import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';
import 'grove_sheet.dart';

Future<bool?> showDiscardReviewSheet(
  BuildContext context, {
  required String title,
  required String explanation,
  required String keepLabel,
  required String discardLabel,
}) {
  FocusScope.of(context).unfocus();
  return showModalBottomSheet<bool>(
    context: context,
    useSafeArea: true,
    isScrollControlled: true,
    builder: (context) => GroveSheet(
      title: title,
      scrollHeader: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(explanation),
          const SizedBox(height: Space.s4),
          Wrap(
            alignment: WrapAlignment.end,
            runSpacing: Space.s2,
            spacing: Space.s2,
            children: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: Text(keepLabel),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                style: FilledButton.styleFrom(
                  backgroundColor: Theme.of(context).grove.danger,
                  foregroundColor: Theme.of(context).grove.canvas,
                ),
                child: Text(discardLabel),
              ),
            ],
          ),
        ],
      ),
    ),
  );
}
