import 'dart:convert';

import 'package:pixez/er/hoster.dart';
import 'package:pixez_weiss/pixez_weiss.dart';

class WeissPlugin {
  static final _api = WeissApi();

  static Future<void> start() async {
    final map = Hoster.hardMap();

    String data = "";
    try {
      if (map.containsKey("doh")) {
        final iMap = Map();
        iMap["doh"] = map["doh"];
        data = json.encode(iMap);
      }
    } catch (e) {}
    await _api.start('9876', data);
  }

  static Future<void> stop() async {
    await _api.stop();
  }

  static Future<void> proxy() async {
    await _api.proxy();
  }
}
