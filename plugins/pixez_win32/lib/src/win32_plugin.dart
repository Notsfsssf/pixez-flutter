import 'messages.g.dart';

class Win32 {
  static final _api = Win32Api();

  /// 判断系统build版本号是否大于 [build]
  static Future<bool> isBuildOrGreater(int build) async {
    try {
      return await _api.isBuildOrGreater(build);
    } catch (e) {
      return false;
    }
  }

  static Future<void> migrationAppData() async {
    await _api.migrationAppData();
  }
}
