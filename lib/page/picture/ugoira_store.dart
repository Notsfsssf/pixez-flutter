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

import 'package:archive/archive.dart';
import 'package:bot_toast/bot_toast.dart';
import 'package:flutter/services.dart';
import 'package:dio/dio.dart';
import 'package:mobx/mobx.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pixez/er/hoster.dart';
import 'package:pixez/er/pixiv_image_source.dart';
import 'package:pixez/er/lprinter.dart';
import 'package:pixez/main.dart';
import 'package:pixez/models/ugoira_metadata_response.dart';
import 'package:pixez/network/api_client.dart';
import 'package:pixez/document_plugin.dart';
import 'package:pixez_saf/pixez_saf.dart';
import 'package:pixez/models/illust.dart';
import 'package:pixez/page/picture/illust_store.dart';
import 'package:pixez_gif/pixez_gif.dart';
import 'package:pixez/store/save_store.dart';

part 'ugoira_store.g.dart';

enum UgoiraStatus { pre, progress, play }

class UgoiraStore = _UgoiraStoreBase with _$UgoiraStore;

abstract class _UgoiraStoreBase with Store {
  final int id;

  _UgoiraStoreBase(this.id);

  @observable
  UgoiraStatus? status;
  @observable
  int count = 0;
  @observable
  int total = 1;
  @observable
  bool isEncoding = false;

  List<FileSystemEntity> drawPool = [];
  UgoiraMetadataResponse? ugoiraMetadataResponse;

  Future<void> export(Illusts illusts) async {
    try {
      Directory tempDir = await getTemporaryDirectory();
      String tempPath = tempDir.path;
      String fullPath = "$tempPath/${id}.zip";
      File fullPathFile = File(fullPath);
      if (fullPathFile.existsSync()) {
        final data = fullPathFile.readAsBytesSync();
        String zipFileName = await buildSaveFileName(illusts, 0, ".zip");
        zipFileName = applySingleFolder(illusts, zipFileName);
        if (Platform.isAndroid) {
          try {
            String? uriString = await SAFPlugin.createFile(
              zipFileName,
              "application/zip",
            );
            uriString!;
            await SAFPlugin.writeUri(uriString, data);
            BotToast.showText(text: "export success");
            return;
          } catch (e) {
            BotToast.showText(text: "export cancelled");
            return;
          }
        }
        final success = await DocumentPlugin.save(data, zipFileName);
        if (success == true) {
          BotToast.showText(text: "export success");
        } else {
          BotToast.showText(text: "export failed");
        }
      } else {
        BotToast.showText(text: "zip file not found, please download first");
      }
    } catch (e) {
      LPrinter.d(e);
      BotToast.showText(text: "export error: ${e.toString()}");
    }
  }

  @action
  Future<void> encodeGif(Illusts illusts) async {
    if (isEncoding) return;
    final frames = ugoiraMetadataResponse?.ugoiraMetadata.frames;
    if (drawPool.isEmpty || frames == null || frames.isEmpty) {
      BotToast.showText(text: "not ready");
      return;
    }
    try {
      isEncoding = true;
      final gifName = await buildSaveFileName(illusts, 0, ".gif");
      BotToast.showText(text: "[Encoding] $gifName");
      final frameDelays = frames.map((frame) => frame.delay).toList();
      final targetName = applySingleFolder(illusts, gifName);
      final files = {
        for (final file in drawPool.whereType<File>())
          file.uri.pathSegments.last: file.path,
      };
      final framePaths = [
        for (final frame in frames)
          files[frame.file] ??
              (throw FileSystemException('GIF frame not found', frame.file)),
      ];
      final tempDir = await (await getTemporaryDirectory()).createTemp('gif_');
      final gifFile = File.fromUri(tempDir.uri.resolve('encoded.gif'));
      final bool? saved;
      try {
        await encodeGifFrames(
          framePaths: framePaths,
          frameDelays: frameDelays,
          outputPath: gifFile.path,
        );
        saved = Platform.isWindows
            ? await DocumentPlugin.save(await gifFile.readAsBytes(), targetName)
            : await DocumentPlugin.saveFromPath(gifFile.path, targetName);
      } finally {
        await tempDir.delete(recursive: true);
      }
      if (saved != true) {
        BotToast.showText(text: "encode failed: could not save GIF");
        return;
      }
      BotToast.showText(text: "[GifSaved] $gifName");
      await _autoBookmarkAfterSave(illusts);
    } on PlatformException catch (e) {
      BotToast.showText(text: "encode failed: ${e.message ?? e.toString()}");
    } catch (e) {
      LPrinter.d(e);
      BotToast.showText(text: "encode failed: $e");
    } finally {
      isEncoding = false;
    }
  }

  /// Downloads the frames when needed and encodes them into a GIF, for
  /// callers that save an ugoira without opening the detail page.
  Future<void> downloadAndEncodeGif(Illusts illusts) async {
    if (!_savingIds.add(id)) {
      BotToast.showText(text: "already saving this ugoira");
      return;
    }
    try {
      await downloadAndUnzip();
      if (status != UgoiraStatus.play) {
        BotToast.showText(text: "ugoira download failed");
        return;
      }
      await encodeGif(illusts);
    } finally {
      _savingIds.remove(id);
    }
  }

  Future<void> _autoBookmarkAfterSave(Illusts illusts) async {
    if (!userSetting.starAfterSave) return;
    final illustStore = IllustStore(illusts.id, illusts);
    if (illustStore.state != 0) return;
    final success = await illustStore.star(
      restrict: userSetting.defaultPrivateLike ? "private" : "public",
    );
    if (success && userSetting.followAfterStar) {
      await illustStore.followAfterStar();
    }
  }

  @action
  unZip() async {
    Directory tempDir = await getTemporaryDirectory();
    String tempPath = tempDir.path;
    String fullPath = "$tempPath/${id}.zip";
    File fullPathFile = File(fullPath);
    try {
      // Read the Zip file from disk.
      final bytes = fullPathFile.readAsBytesSync();

      // Decode the Zip file
      final archive = ZipDecoder().decodeBytes(bytes);

      // Extract the contents of the Zip archive to disk.
      for (final file in archive) {
        final filename = file.name;
        if (file.isFile) {
          final data = file.content as List<int>;
          File('$tempPath/$id/' + filename)
            ..createSync(recursive: true)
            ..writeAsBytesSync(data);
        } else {
          Directory('$tempPath/$id/' + filename)..create(recursive: true);
        }
      }
      Directory zipDirectory = Directory('$tempPath/$id/');
      var listSync = zipDirectory.listSync();
      listSync.sort((l, r) => l.path.compareTo(r.path));
      drawPool = listSync;
      status = UgoiraStatus.play;
    } catch (e) {
      if (fullPathFile.existsSync()) fullPathFile.deleteSync();
      if (Directory('$tempPath/$id/').existsSync()) {
        Directory('$tempPath/$id/').deleteSync(recursive: true);
      }
      status = UgoiraStatus.pre;
    }
  }

  // Stores of the same illust share the temporary zip and frame folder, so
  // their downloads run one after another.
  static final Map<int, Future<void>> _pendingDownloads = {};
  static final Set<int> _savingIds = {};

  @action
  downloadAndUnzip() async {
    status = UgoiraStatus.progress;
    final previous = (_pendingDownloads[id] ?? Future<void>.value())
        .catchError((_) {});
    final task = previous.then((_) => _downloadAndUnzip());
    _pendingDownloads[id] = task;
    try {
      await task;
    } finally {
      if (identical(_pendingDownloads[id], task)) _pendingDownloads.remove(id);
    }
  }

  Future<void> _downloadAndUnzip() async {
    Directory tempDir = await getTemporaryDirectory();
    String tempPath = tempDir.path;
    String fullPath = "$tempPath/$id.zip";
    File fullPathFile = File(fullPath);
    try {
      ugoiraMetadataResponse = await apiClient.getUgoiraMetadata(id);
      String zipUrl = ugoiraMetadataResponse!.ugoiraMetadata.zipUrls.medium;
      final sourceZipUrl = PixivImageSource.resolve(
        zipUrl,
        networkMode: userSetting.networkMode,
        pictureSource: userSetting.pictureSource,
      );
      if (!fullPathFile.existsSync()) {
        var dio = Dio(
          BaseOptions(
            headers: Hoster.header(
              url: ugoiraMetadataResponse!.ugoiraMetadata.zipUrls.medium,
            ),
          ),
        );
        if (userSetting.networkMode.usesCompatibleConnection) {
          dio.httpClientAdapter = await ApiClient.createCompatibleClient();
        }
        await dio.download(
          sourceZipUrl,
          fullPath,
          onReceiveProgress: (int count, int total) {
            this.count = count;
            this.total = total;
          },
          deleteOnError: true,
        );
      }
      await unZip();
    } catch (e) {
      if (fullPathFile.existsSync()) fullPathFile.deleteSync();
      if (Directory('$tempPath/$id/').existsSync()) {
        Directory('$tempPath/$id/').deleteSync(recursive: true);
      }
      status = UgoiraStatus.pre;
    }
  }
}
