/*
 * Copyright (C) 2020. by perol_notsf, All rights reserved
 *
 * This program is free software: you can redistribute it and/or modify it under
 * the terms of the GNU General Public License as published by the Free Software
 * Foundation, either version 3 of the License, or (at your option) any later version.
 *
 * This program is distributed in the hope that it will be useful, but WITHOUT ANY
 * WARRANTY; without even the implied warranty of MERCHANTABILITY or FITNESS
 * FOR A PARTICULAR PURPOSE.  See the GNU General Public License for more details.
 *
 * You should have received a copy of the GNU General Public License along with
 * this program. If not, see <http://www.gnu.org/licenses/>.
 *
 */

import 'dart:io';

import 'package:bot_toast/bot_toast.dart';
import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pixez/er/prefer.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'directory_store.freezed.dart';
part 'directory_store.g.dart';

@freezed
abstract class DirectoryState with _$DirectoryState {
  const factory DirectoryState({
    String? path,
    @Default(false) bool checkSuccess,
    @Default([]) List<FileSystemEntity> list,
  }) = _DirectoryState;
}

@riverpod
class DirectoryStore extends _$DirectoryStore {
  @override
  DirectoryState build() {
    return const DirectoryState();
  }

  Future<void> enterFolder(Directory fileSystemEntity) async {
    try {
      state = state.copyWith(
        path: fileSystemEntity.path,
        list: fileSystemEntity.listSync(),
      );
    } on Exception catch (e) {
      print('Exception details:\n $e');
      BotToast.showText(text: e.toString());
    } catch (e, s) {
      print('Exception details:\n $e');
      print('Stack trace:\n $s');
      BotToast.showText(text: s.toString());
    }
  }

  Future<void> undo() async {
    final path = "/storage/emulated/0/Pictures";
    state = state.copyWith(path: path, list: Directory(path).listSync());
  }

  Future<void> check() async {
    if (!state.path!.contains("/storage/emulated/0")) {
      return;
    }
    await Prefer.setString("store_path", state.path!);
    if (!ref.mounted) return;
    state = state.copyWith(checkSuccess: true);
  }

  Future<void> backFolder() async {
    try {
      final fileSystemEntity = Directory(state.path!).parent;
      if (!fileSystemEntity.path.contains("/storage/emulated/0")) {
        return;
      }
      state = state.copyWith(
        path: fileSystemEntity.path,
        list: fileSystemEntity.listSync(),
      );
    } on Exception catch (e) {
      print('Exception details:\n $e');
      BotToast.showText(text: e.toString());
    } catch (e, s) {
      print('Exception details:\n $e');
      print('Stack trace:\n $s');
      BotToast.showText(text: s.toString());
    }
  }

  void setPath(String result) {
    state = state.copyWith(path: result);
  }

  Future<void> init(String? initPath) async {
    try {
      final path =
          initPath ??
          Prefer.getString("store_path") ??
          (await getExternalStorageDirectory())!.path; //绝了
      if (!ref.mounted) return;
      final directory = Directory(path);
      if (!directory.existsSync()) {
        directory.createSync();
      }
      state = state.copyWith(path: path, list: Directory(path).listSync());
    } on Exception catch (e) {
      print('Exception details:\n $e');
      BotToast.showText(text: e.toString());
    } catch (e, s) {
      print('Exception details:\n $e');
      print('Stack trace:\n $s');
      BotToast.showText(text: s.toString());
    }
  }
}
