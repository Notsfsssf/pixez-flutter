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
import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pixez/er/hoster.dart';
import 'package:pixez/er/pixiv_image_source.dart';
import 'package:pixez/er/lprinter.dart';
import 'package:pixez/models/ugoira_metadata_response.dart';
import 'package:pixez/network/api_client.dart';
import 'package:pixez/file_service_plugin.dart';
import 'package:pixez/models/illust.dart';
import 'package:pixez/page/picture/illust_store.dart';
import 'package:pixez/store/save_store.dart';
import 'package:pixez/store/user_setting.dart';
import 'package:pixez_gif/pixez_gif.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'ugoira_store.freezed.dart';
part 'ugoira_store.g.dart';

enum UgoiraStatus { pre, progress, play }

@freezed
abstract class UgoiraState with _$UgoiraState {
  const factory UgoiraState({
    UgoiraStatus? status,
    @Default(0) int count,
    @Default(1) int total,
    @Default(false) bool isEncoding,
    @Default([]) List<FileSystemEntity> drawPool,
    UgoiraMetadataResponse? ugoiraMetadataResponse,
  }) = _UgoiraState;
}

@riverpod
class UgoiraStore extends _$UgoiraStore {
  @override
  UgoiraState build(int id) {
    return const UgoiraState();
  }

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
            final saved = await FileServicePlugin.saveBytesAs(
              data: data,
              fileName: zipFileName,
              mimeType: 'application/zip',
            );
            BotToast.showText(
              text: saved ? "export success" : "export cancelled",
            );
            return;
          } catch (e) {
            BotToast.showText(text: "export cancelled");
            return;
          }
        }
        final success = await FileServicePlugin.saveBytes(data, zipFileName);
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

  Future<void> encodeGif(Illusts illusts) async {
    if (state.isEncoding) return;
    final frames = state.ugoiraMetadataResponse?.ugoiraMetadata.frames;
    if (state.drawPool.isEmpty || frames == null || frames.isEmpty) {
      BotToast.showText(text: "not ready");
      return;
    }
    try {
      state = state.copyWith(isEncoding: true);
      final gifName = await buildSaveFileName(illusts, 0, ".gif");
      BotToast.showText(text: "[Encoding] $gifName");
      final frameDelays = frames.map((frame) => frame.delay).toList();
      final targetName = applySingleFolder(illusts, gifName);
      final files = {
        for (final file in state.drawPool.whereType<File>())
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
            ? await FileServicePlugin.saveBytes(
                await gifFile.readAsBytes(),
                targetName,
              )
            : await FileServicePlugin.saveFile(gifFile.path, targetName);
      } finally {
        await tempDir.delete(recursive: true);
      }
      if (saved != true) {
        BotToast.showText(text: "encode failed: could not save GIF");
        return;
      }
      BotToast.showText(text: "[GifSaved] $gifName");
      if (!ref.mounted) return;
      await _autoBookmarkAfterSave(illusts);
    } on PlatformException catch (e) {
      BotToast.showText(text: "encode failed: ${e.message ?? e.toString()}");
    } catch (e) {
      LPrinter.d(e);
      BotToast.showText(text: "encode failed: $e");
    } finally {
      if (ref.mounted) {
        state = state.copyWith(isEncoding: false);
      }
    }
  }

  Future<void> _autoBookmarkAfterSave(Illusts illusts) async {
    final setting = ref.read(userSettingProvider);
    if (!setting.starAfterSave) return;
    final provider = illustStoreProvider(illusts.id, illusts);
    if (ref.read(provider).state != 0) return;
    final success = await ref
        .read(provider.notifier)
        .star(restrict: setting.defaultPrivateLike ? "private" : "public");
    if (success && setting.followAfterStar) {
      await ref.read(provider.notifier).followAfterStar();
    }
  }

  Future<void> unZip() async {
    Directory tempDir = await getTemporaryDirectory();
    if (!ref.mounted) return;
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
      state = state.copyWith(drawPool: listSync, status: UgoiraStatus.play);
    } catch (e) {
      if (fullPathFile.existsSync()) fullPathFile.deleteSync();
      if (Directory('$tempPath/$id/').existsSync()) {
        Directory('$tempPath/$id/').deleteSync(recursive: true);
      }
      state = state.copyWith(status: UgoiraStatus.pre);
    }
  }

  Future<void> downloadAndUnzip() async {
    state = state.copyWith(status: UgoiraStatus.progress);
    Directory tempDir = await getTemporaryDirectory();
    String tempPath = tempDir.path;
    String fullPath = "$tempPath/$id.zip";
    File fullPathFile = File(fullPath);
    try {
      final ugoiraMetadataResponse = await apiClient.getUgoiraMetadata(id);
      if (!ref.mounted) return;
      state = state.copyWith(ugoiraMetadataResponse: ugoiraMetadataResponse);
      String zipUrl =
          state.ugoiraMetadataResponse!.ugoiraMetadata.zipUrls.medium;
      final setting = ref.read(userSettingProvider);
      final sourceZipUrl = PixivImageSource.resolve(
        zipUrl,
        networkMode: setting.networkMode,
        pictureSource: setting.pictureSource,
      );
      if (!fullPathFile.existsSync()) {
        var dio = Dio(
          BaseOptions(
            headers: Hoster.header(
              url: state.ugoiraMetadataResponse!.ugoiraMetadata.zipUrls.medium,
            ),
          ),
        );
        if (setting.networkMode.usesAppTransport) {
          dio.httpClientAdapter = await ApiClient.createCompatibleClient();
          if (!ref.mounted) return;
        }
        dio.download(
          sourceZipUrl,
          fullPath,
          onReceiveProgress: (int count, int total) {
            if (!ref.mounted) return;
            state = state.copyWith(count: count, total: total);
            if (count / total == 1) {
              unZip();
            }
          },
          deleteOnError: true,
        );
      } else {
        unZip();
      }
    } catch (e) {
      if (!ref.mounted) return;
      if (fullPathFile.existsSync()) fullPathFile.deleteSync();
      if (Directory('$tempPath/$id/').existsSync()) {
        Directory('$tempPath/$id/').deleteSync(recursive: true);
      }
      state = state.copyWith(status: UgoiraStatus.pre);
    }
  }
}
