import 'package:flutter/material.dart';
import '../../theme/app_tokens.dart';

/// The theme provides the only drag handle.
class GroveSheet extends StatelessWidget {
  const GroveSheet({
    required this.title,
    required this.child,
    this.subtitle,
    this.actions,
    this.scrollHeader = false,
    super.key,
  });
  final String title;
  final String? subtitle;
  final Widget child;
  final Widget? actions;
  final bool scrollHeader;
  @override
  Widget build(BuildContext context) {
    final heading = [
      Text(title, style: Theme.of(context).textTheme.headlineSmall),
      if (subtitle != null)
        Text(subtitle!, style: Theme.of(context).textTheme.bodyMedium),
      const SizedBox(height: Space.s4),
    ];
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          0,
          20,
          20 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * .85,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (!scrollHeader) ...heading,
              Flexible(
                child: SingleChildScrollView(
                  child: scrollHeader
                      ? Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [...heading, child],
                        )
                      : child,
                ),
              ),
              if (actions != null) ...[
                const SizedBox(height: Space.s4),
                actions!,
              ],
            ],
          ),
        ),
      ),
    );
  }
}
