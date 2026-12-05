import 'package:flutter/services.dart';

/// Platform channel bridge for syncing window titlebar metadata and theme on Linux.
class WindowChrome {
  WindowChrome._();

  static const MethodChannel _channel = MethodChannel('mars/window');

  /// Updates the native Linux GTK header bar theme between Light and Dark modes.
  static Future<void> setDarkTheme(bool isDark) async {
    try {
      await _channel.invokeMethod<void>('setTheme', {'dark': isDark});
    } on MissingPluginException {
      // Ignored in headless tests and unsupported platforms.
    } on PlatformException {
      // Ignored if the native window channel rejects the call.
    }
  }

  /// Updates the native window title and header bar context subtitle.
  static Future<void> setWindowMeta({
    required String title,
    required String subtitle,
  }) async {
    try {
      await _channel.invokeMethod<void>('setWindowMeta', {
        'title': title,
        'subtitle': subtitle,
      });
    } on MissingPluginException {
      // Ignored in headless tests and unsupported platforms.
    } on PlatformException {
      // Ignored if the native window channel rejects the call.
    }
  }
}
