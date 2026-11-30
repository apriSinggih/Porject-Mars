import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

const List<String> kSupportedHttpMethods = [
  'GET',
  'POST',
  'PUT',
  'PATCH',
  'DELETE',
];

Color httpMethodColor(
  String method,
  ColorScheme scheme, {
  AppClayColors? clay,
}) {
  return switch (method.toUpperCase()) {
    'GET' => clay?.successInk ?? AppPalette.success,
    'POST' => clay?.warningInk ?? AppPalette.warning,
    'PUT' => clay?.infoInk ?? AppPalette.info,
    'PATCH' => clay?.pinkInk ?? AppPalette.pinkInk,
    'DELETE' => scheme.error,
    _ => scheme.onSurfaceVariant,
  };
}

class HttpMethodBadge extends StatelessWidget {
  const HttpMethodBadge({
    super.key,
    required this.method,
    this.compact = false,
    this.plain = false,
  });

  final String method;
  final bool compact;
  final bool plain;

  @override
  Widget build(BuildContext context) {
    final normalized = method.trim().isEmpty ? 'GET' : method.toUpperCase();
    final color = httpMethodColor(
      normalized,
      Theme.of(context).colorScheme,
      clay: context.clay,
    );

    if (plain) {
      return SizedBox(
        width: compact ? 38 : 44,
        child: Text(
          normalized,
          style: TextStyle(
            color: color,
            fontSize: compact ? 10.5 : 11.5,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.3,
            fontFamily: 'monospace',
          ),
        ),
      );
    }

    return Container(
      constraints: BoxConstraints(minWidth: compact ? 44 : 54),
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 6 : 8,
        vertical: compact ? 2 : 3,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(7),
        border: Border.all(color: color.withValues(alpha: 0.24)),
      ),
      child: Text(
        normalized,
        textAlign: TextAlign.center,
        style: TextStyle(
          color: color,
          fontSize: compact ? 10.5 : 11.5,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.3,
          fontFamily: 'monospace',
        ),
      ),
    );
  }
}
