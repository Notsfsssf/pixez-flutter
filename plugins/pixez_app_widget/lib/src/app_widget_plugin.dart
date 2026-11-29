import 'dart:io';

import 'messages.g.dart';

class AppWidgetPlugin {
  static final _api = AppWidgetApi();

  static Future<void> setRecommendType(String type) async {
    if (!Platform.isAndroid && !Platform.isIOS) {
      return;
    }
    await _api.setRecommendType(type);
  }
}
