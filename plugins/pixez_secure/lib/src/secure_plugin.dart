import 'dart:io';

import 'messages.g.dart';

class SecurePlugin {
  static final _api = SecureApi();

  static Future<void> configSecureWindow(bool enabled) async {
    try {
      if (Platform.isAndroid) {
        await _api.configSecureWindow(enabled);
      }
    } catch (e) {}
  }
}
