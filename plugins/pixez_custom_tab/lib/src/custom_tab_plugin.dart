import 'dart:io';

import 'package:url_launcher/url_launcher_string.dart';

import 'messages.g.dart';

class CustomTabPlugin {
  static final _api = CustomTabApi();

  static Future<void> launch(String url) async {
    if (Platform.isAndroid) {
      await _api.launch(url);
    } else {
      await launchUrlString(url);
    }
  }
}
