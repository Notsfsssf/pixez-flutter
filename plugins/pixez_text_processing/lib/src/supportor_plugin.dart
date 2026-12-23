import 'dart:io';

import 'messages.g.dart';

class ResolvePack {
  final String package;
  final String name;

  ResolvePack(this.package, this.name);
}

class SupportorPlugin {
  static final _api = TextProcessingApi();
  static var supportTranslate = false;

  static Future<bool> processText() async {
    final result = Platform.isAndroid && await _api.canProcessText();
    supportTranslate = result;
    return result;
  }

  static Future<void> start(String text) async {
    if (Platform.isAndroid) await _api.processText(text);
  }
}
