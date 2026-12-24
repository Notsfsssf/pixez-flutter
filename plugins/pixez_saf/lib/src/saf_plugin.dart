import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';

import 'messages.g.dart';

class SAFPlugin {
  static final _api = SafApi();

  static Future<String?> createFile(String name, String type) =>
      _api.createFile(name, type);

  static Future<void> writeUri(String uri, Uint8List data) =>
      _api.writeUri(uri, data);

  static Future<Uint8List?> openFile() async {
    if (Platform.isIOS) {
      try {
        final result = await FilePicker.pickFile();
        return await result!.readAsBytes();
      } catch (e) {}
      return null;
    }
    return _api.openFile('application/json');
  }
}
