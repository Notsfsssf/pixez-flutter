import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:pixez/er/app_container.dart';
import 'package:pixez/store/user_setting.dart';
import 'package:pixez_document/pixez_document.dart';
import 'package:pixez_saf/pixez_saf.dart';

/// 统一文件导入、导出和图片保存的平台接口。
///
/// saveBytes/saveFile 按应用配置保存到目录或相册，
/// pickBytes/saveBytesAs 通过选择器读取文件或另存为。
/// 同时提供保存目录管理、文件存在检查和保存权限操作。
class FileServicePlugin {
  static final _safApi = SafApi();
  static final _documentApi = DocumentApi();

  static int _resolveSaveMode(int? saveMode) =>
      saveMode ?? appContainer.read(userSettingProvider).saveMode;

  static Future<bool?> saveBytes(
    Uint8List data,
    String fileName, {
    bool clearOld = false,
    int? saveMode,
  }) {
    return _documentApi.save(
      data,
      fileName,
      _resolveSaveMode(saveMode),
      clearOld,
    );
  }

  static Future<bool?> saveFile(
    String sourcePath,
    String fileName, {
    bool clearOld = false,
    int? saveMode,
  }) {
    return _documentApi.saveFromPath(
      sourcePath,
      fileName,
      _resolveSaveMode(saveMode),
      clearOld,
    );
  }

  static Future<bool?> checkPermission() {
    return _documentApi.permissionStatus();
  }

  static Future<bool?> requestPermission() {
    return _documentApi.requestPermission();
  }

  static Future<bool?> exists(String fileName, {int? saveMode}) {
    return _documentApi.exist(fileName, _resolveSaveMode(saveMode));
  }

  static Future<String?> getSaveDir({int? saveMode}) {
    return _documentApi.getPath(_resolveSaveMode(saveMode));
  }

  static Future<String?> pickSaveDir({int? saveMode}) {
    return _documentApi.choiceFolder(_resolveSaveMode(saveMode));
  }

  static Future<Uint8List?> pickBytes({
    String mimeType = '*/*',
    List<String>? allowedExtensions,
  }) async {
    if (Platform.isAndroid) {
      return _safApi.openFile(mimeType);
    }
    final file = await FilePicker.pickFile(
      type: allowedExtensions == null ? FileType.any : FileType.custom,
      allowedExtensions: allowedExtensions,
    );
    if (file == null) return null;
    return file.readAsBytes();
  }

  static Future<bool> saveBytesAs({
    required Uint8List data,
    required String fileName,
    String mimeType = 'application/octet-stream',
  }) async {
    if (Platform.isAndroid) {
      final uri = await _safApi.createFile(fileName, mimeType);
      if (uri == null) return false;
      await _safApi.writeUri(uri, data);
      return true;
    }

    final uri = await FilePicker.saveFile(
      fileName: fileName,
      bytes: data,
      mimeType: mimeType,
    );
    return uri != null;
  }
}
