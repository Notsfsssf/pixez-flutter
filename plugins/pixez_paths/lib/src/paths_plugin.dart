import 'messages.g.dart';

class Paths {
  static final _api = PathsApi();

  static Future<void> setApplicationSupportDirectory(String path) =>
      _api.setApplicationSupportDirectory(path);
}
