import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:provider/provider.dart';

import '../providers/accessibility_provider.dart';

class AccessibleAction extends StatelessWidget {
  const AccessibleAction({
    super.key,
    required this.label,
    required this.child,
  });

  final String label;
  final Widget child;

  static void announce(BuildContext context, String message) {
    final provider = context.read<AccessibilityProvider>();
    if (!provider.screenReaderHintsEnabled) return;
    final direction = Directionality.of(context);
    SemanticsService.announce(message, direction);
  }

  @override
  Widget build(BuildContext context) {
    final enabled = context.select<AccessibilityProvider, bool>(
      (provider) => provider.screenReaderHintsEnabled,
    );
    if (!enabled) return child;
    return Semantics(
      label: label,
      button: true,
      child: Tooltip(message: label, child: child),
    );
  }
}
