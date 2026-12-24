import 'dart:convert';

import 'package:pixez/models/illust.dart';
import 'package:pixez_js_eval/pixez_js_eval.dart';

class JSEvalPlugin {
  static final _api = JsEvalApi();

  static Future<String?> eval(
    Illusts illusts,
    String func,
    int part,
    String memType,
  ) => _api.eval(jsonEncode(illusts.toJson()), func, part, memType);
}
