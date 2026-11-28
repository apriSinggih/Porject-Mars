import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Clean, modern solid panel with a crisp 1px border and subtle vertical
/// ambient shadow.
class SurfacePanel extends StatelessWidget {
  const SurfacePanel({
    super.key,
    required this.child,
    this.borderRadius = 14,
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
      (borderRadius - 1).clamp(0, double.infinity),
    );

    return DecoratedBox(
      decoration: BoxDecoration(
        color: elevated ? clay.panelElevated : clay.panelSurface,
        borderRadius: radius,
        border: Border.all(color: clay.panelBorder),
        boxShadow: [
          BoxShadow(
            color: clay.clayShadow,
            offset: const Offset(0, 4),
            blurRadius: 16,
            spreadRadius: -2,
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
