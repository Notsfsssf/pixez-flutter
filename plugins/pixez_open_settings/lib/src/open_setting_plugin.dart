import 'messages.g.dart';

class OpenSettingPlugin {
  static final _api = OpenSettingsApi();

  //ACTION_APP_OPEN_BY_DEFAULT_SETTINGS
  static Future<void> open() => _api.open();
}
