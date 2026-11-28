import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Soft solid Claymorphism panel that adapts cleanly between light and dark mode.
class SurfacePanel extends StatelessWidget {
  const SurfacePanel({
    super.key,
    required this.child,
    this.borderRadius = 18,
    this.padding,
    this.elevated = false,
  });

  final Widget child;
  final double borderRadius;
  final EdgeInsetsGeometry? padding;
  final bool elevated;

  @override
  Widget build(BuildContext context) {
    final clay = context.clay;
    final radius = BorderRadius.circular(borderRadius);
    final innerRadius = BorderRadius.circular(
      (borderRadius - 2.5).clamp(0, double.infinity),
    );

    return DecoratedBox(
      decoration: BoxDecoration(
        color: elevated ? clay.panelElevated : clay.panelSurface,
        borderRadius: radius,
        border: Border.all(
          color: elevated ? clay.panelBorderStrong : clay.panelBorder,
          width: 2.5,
        ),
        boxShadow: [
          BoxShadow(
            color: clay.clayShadow,
            offset: const Offset(4, 6),
            blurRadius: 14,
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: innerRadius,
        child: Material(
          type: MaterialType.transparency,
          child: padding == null
              ? child
              : Padding(padding: padding!, child: child),
        ),
      ),
    );
  }
}
