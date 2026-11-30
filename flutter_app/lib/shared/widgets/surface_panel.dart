import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Neumorphic panel with dual light/dark soft shadows on a unified base
/// surface, supporting both raised and recessed (inset) styles.
class SurfacePanel extends StatelessWidget {
  const SurfacePanel({
    super.key,
    required this.child,
    this.borderRadius = 20,
    this.padding,
    this.elevated = false,
    this.inset = false,
  });

  final Widget child;
  final double borderRadius;
  final EdgeInsetsGeometry? padding;
  final bool elevated;
  final bool inset;

  @override
  Widget build(BuildContext context) {
    if (inset) {
      return NeuInsetBox(
        borderRadius: borderRadius,
        padding: padding,
        child: child,
      );
    }

    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final clay = context.clay;
    final radius = BorderRadius.circular(borderRadius);
    final innerRadius = BorderRadius.circular(
      (borderRadius - 1).clamp(0, double.infinity),
    );

    final backgroundColor = elevated ? clay.panelElevated : clay.panelSurface;
    final subtleEdge = isDark
        ? Colors.white.withValues(alpha: 0.04)
        : Colors.white.withValues(alpha: 0.50);

    return DecoratedBox(
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: radius,
        border: Border.all(color: subtleEdge),
        boxShadow: [
          BoxShadow(
            color: clay.neuLightShadow,
            offset: const Offset(-6, -6),
            blurRadius: 14,
            spreadRadius: 0,
          ),
          BoxShadow(
            color: clay.clayShadow,
            offset: const Offset(6, 6),
            blurRadius: 16,
            spreadRadius: -1,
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

/// Recessed (concave) Neumorphic container with real inner shadows painted
/// inside a clipped rounded rectangle.
class NeuInsetBox extends StatelessWidget {
  const NeuInsetBox({
    super.key,
    required this.child,
    this.borderRadius = 12,
    this.padding,
    this.color,
    this.borderColor,
    this.height,
  });

  final Widget child;
  final double borderRadius;
  final EdgeInsetsGeometry? padding;
  final Color? color;
  final Color? borderColor;
  final double? height;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final clay = context.clay;
    final radius = BorderRadius.circular(borderRadius);

    final content = padding == null
        ? child
        : Padding(padding: padding!, child: child);

    Widget box = DecoratedBox(
      decoration: BoxDecoration(
        color: color ?? clay.panelInset,
        borderRadius: radius,
        border: Border.all(
          color: borderColor ?? clay.panelBorder.withValues(alpha: 0.7),
        ),
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: CustomPaint(
          foregroundPainter: _NeuInnerShadowPainter(
            borderRadius: borderRadius,
            darkShadow: clay.clayShadow.withValues(alpha: isDark ? 0.85 : 0.72),
            lightHighlight: clay.neuLightShadow.withValues(
              alpha: isDark ? 0.55 : 0.90,
            ),
          ),
          child: content,
        ),
      ),
    );

    if (height != null) {
      box = SizedBox(height: height, child: box);
    }
    return box;
  }
}

class _NeuInnerShadowPainter extends CustomPainter {
  const _NeuInnerShadowPainter({
    required this.borderRadius,
    required this.darkShadow,
    required this.lightHighlight,
  });

  final double borderRadius;
  final Color darkShadow;
  final Color lightHighlight;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;

    final rect = Offset.zero & size;
    final rrect = RRect.fromRectAndRadius(
      rect,
      Radius.circular(borderRadius),
    );

    canvas.save();
    canvas.clipRRect(rrect);

    final outerRect = rect.inflate(24);
    final invertedPath = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(outerRect)
      ..addRRect(rrect);

    // Top-left dark inner shadow.
    canvas.save();
    canvas.translate(2.5, 2.5);
    canvas.drawPath(
      invertedPath,
      Paint()
        ..color = darkShadow
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4.5),
    );
    canvas.restore();

    // Bottom-right light inner highlight.
    canvas.save();
    canvas.translate(-2.5, -2.5);
    canvas.drawPath(
      invertedPath,
      Paint()
        ..color = lightHighlight
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4.0),
    );
    canvas.restore();

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _NeuInnerShadowPainter oldDelegate) {
    return oldDelegate.borderRadius != borderRadius ||
        oldDelegate.darkShadow != darkShadow ||
        oldDelegate.lightHighlight != lightHighlight;
  }
}

/// Raised Neumorphic button with hover glow, soft dual outer shadows,
/// and subtle press depression.
class NeuButton extends StatefulWidget {
  const NeuButton({
    super.key,
    required this.onPressed,
    required this.child,
    this.borderRadius = 12,
    this.padding = const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
    this.width,
    this.height,
    this.activeBorderColor,
    this.isPrimaryNitro = false,
  });

  final VoidCallback? onPressed;
  final Widget child;
  final double borderRadius;
  final EdgeInsetsGeometry padding;
  final double? width;
  final double? height;
  final Color? activeBorderColor;
  final bool isPrimaryNitro;

  @override
  State<NeuButton> createState() => _NeuButtonState();
}

class _NeuButtonState extends State<NeuButton> {
  bool _hovered = false;
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final clay = context.clay;
    final enabled = widget.onPressed != null;
    final radius = BorderRadius.circular(widget.borderRadius);

    final Color bgColor;
    final Color borderColor;
    final List<BoxShadow> shadows;

    if (widget.isPrimaryNitro) {
      bgColor = enabled
          ? (_hovered ? AppPalette.nitroOrangeHover : clay.nitroOrange)
          : clay.nitroOrange.withValues(alpha: 0.40);
      borderColor = enabled
          ? (_hovered ? AppPalette.nitroOrangeHover : clay.nitroOrange)
          : clay.panelBorder;
      shadows = !enabled || _pressed
          ? const <BoxShadow>[]
          : [
              BoxShadow(
                color: clay.nitroOrange.withValues(
                  alpha: _hovered ? 0.52 : 0.34,
                ),
                offset: const Offset(0, 4),
                blurRadius: _hovered ? 14 : 10,
                spreadRadius: -1,
              ),
            ];
    } else {
      bgColor = enabled ? clay.panelElevated : clay.panelSurface;
      borderColor = enabled
          ? (_hovered
                ? (widget.activeBorderColor ??
                      clay.royalBlue.withValues(alpha: 0.55))
                : (widget.activeBorderColor ??
                      (isDark
                          ? Colors.white.withValues(alpha: 0.05)
                          : Colors.white.withValues(alpha: 0.65))))
          : clay.panelBorder.withValues(alpha: 0.5);
      shadows = !enabled
          ? const <BoxShadow>[]
          : _pressed
          ? [
              BoxShadow(
                color: clay.clayShadow.withValues(alpha: 0.45),
                offset: const Offset(1, 1),
                blurRadius: 3,
              ),
            ]
          : [
              BoxShadow(
                color: clay.neuLightShadow,
                offset: const Offset(-3, -3),
                blurRadius: 7,
              ),
              BoxShadow(
                color: clay.clayShadow,
                offset: const Offset(3, 3),
                blurRadius: 8,
              ),
            ];
    }

    final fgColor = widget.isPrimaryNitro
        ? Colors.white
        : enabled
        ? clay.royalBlue
        : theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.55);

    Widget body = AnimatedContainer(
      duration: const Duration(milliseconds: 160),
      curve: Curves.easeOut,
      width: widget.width,
      height: widget.height,
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: radius,
        border: Border.all(color: borderColor),
        boxShadow: shadows,
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: radius,
          hoverColor: Colors.transparent,
          onTap: widget.onPressed,
          onHighlightChanged: (active) {
            if (_pressed != active) {
              setState(() => _pressed = active);
            }
          },
          child: Padding(
            padding: widget.padding,
            child: Center(
              widthFactor: widget.width == null ? 1 : null,
              heightFactor: widget.height == null ? 1 : null,
              child: DefaultTextStyle.merge(
                style: TextStyle(
                  color: fgColor,
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                ),
                child: IconTheme.merge(
                  data: IconThemeData(color: fgColor, size: 16),
                  child: widget.child,
                ),
              ),
            ),
          ),
        ),
      ),
    );

    return MouseRegion(
      cursor: enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() {
        _hovered = false;
        _pressed = false;
      }),
      child: body,
    );
  }
}
