/*
 * Copyright (C) 2020. by perol_notsf, All rights reserved
 *
 * This program is free software: you can redistribute it and/or modify it under
 * the terms of the GNU General Public License as published by the Free Software
 * Foundation, either version 3 of the License, or (at your option) any later version.
 *
 *  This program is distributed in the hope that it will be useful, but WITHOUT ANY
 *  WARRANTY; without even the implied warranty of MERCHANTABILITY or FITNESS
 *  FOR A PARTICULAR PURPOSE.  See the GNU General Public License for more details.
 *
 *  You should have received a copy of the GNU General Public License along with
 *  this program. If not, see <http://www.gnu.org/licenses/>.
 */

import 'package:flutter/services.dart';
import 'package:pixez/er/app_container.dart';
import 'package:pixez/store/user_setting.dart';
import 'package:pixez_document/pixez_document.dart';

class DocumentPlugin {
  static final _api = DocumentApi();

  static Future<bool?> save(
    Uint8List uint8list,
    String fileName, {
    bool clearOld = false,
    int? saveMode,
  }) async {
    return _api.save(
      uint8list,
      fileName,
      saveMode ?? appContainer.read(userSettingProvider).saveMode,
      clearOld,
    );
  }

  static Future<bool?> saveFromPath(
    String sourcePath,
    String fileName, {
    bool clearOld = false,
    int? saveMode,
  }) async {
    return _api.saveFromPath(
      sourcePath,
      fileName,
      saveMode ?? appContainer.read(userSettingProvider).saveMode,
      clearOld,
    );
  }

  static Future<bool?> openSave(Uint8List uint8list, String fileName) {
    return _api.openSave(uint8list, fileName);
  }

  static Future<bool?> permissionStatus() async {
    return _api.permissionStatus();
  }

  static Future<bool?> requestPermission() async {
    return _api.requestPermission();
  }

  static Future<bool?> exist(String fileName, {int? saveMode}) async {
    return _api.exist(fileName,
        saveMode ?? appContainer.read(userSettingProvider).saveMode);
  }

  static Future<int> deleteFiles(List<String> fileNames, {int? saveMode}) {
    return _api.deleteFiles(
      fileNames,
      saveMode ?? appContainer.read(userSettingProvider).saveMode,
    );
  }

  static Future<String?> getPath({int? saveMode}) => _api.getPath(
      saveMode ?? appContainer.read(userSettingProvider).saveMode);

  static Future<String?> choiceFolder({int? saveMode}) => _api.choiceFolder(
      saveMode ?? appContainer.read(userSettingProvider).saveMode);
}
