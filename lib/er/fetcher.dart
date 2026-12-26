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

import 'dart:io';

import 'dart:isolate';

import 'package:dio/dio.dart';
import 'package:dio_compatibility_layer/dio_compatibility_layer.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:pixez/network/pixiv_cache_manager.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pixez/component/pixiv_image.dart';
import 'package:pixez/document_plugin.dart';
import 'package:pixez/er/app_container.dart';
import 'package:pixez/er/hoster.dart';
import 'package:pixez/er/lprinter.dart';
import 'package:pixez/er/pixiv_image_source.dart';
import 'package:pixez/er/toaster.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/models/illust.dart';
import 'package:pixez/models/task_persist.dart';
import 'package:pixez/network/network_mode.dart';
import 'package:pixez/network/pixez_network_settings.dart';
import 'package:pixez/store/save_store.dart';
import 'package:pixez/page/splash/splash_store.dart';
import 'package:pixez/store/user_setting.dart';
import 'package:pixez/utils/haptic_util.dart';
import 'package:quiver/collection.dart';
import 'package:rhttp/rhttp.dart' as r;
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'fetcher.g.dart';

enum IsoTaskState { INIT, APPEND, PROGRESS, ERROR, COMPLETE, RELOAD }

class IsoContactBean {
  final IsoTaskState state;
  final dynamic data;

  IsoContactBean({required this.state, required this.data});
}

class IsoProgressBean {
  final int min, total;
  final String url;

  IsoProgressBean({required this.min, required this.total, required this.url});
}

class TaskBean {
  String? url;
  Illusts? illusts;
  String? fileName;
  String? savePath;
  String? source;
  String? host;
  NetworkMode? networkMode;
  String? proxyUrl;

  TaskBean({
    required this.url,
    required this.illusts,
    required this.fileName,
    required this.savePath,
    this.networkMode,
    this.proxyUrl,
    this.host,
    this.source,
  });
}

class NetworkReloadMessage {
  final NetworkMode networkMode;
  final String? source;
  final String? proxyUrl;

  NetworkReloadMessage({
    required this.networkMode,
    required this.source,
    required this.proxyUrl,
  });
}

class Fetcher {
  BuildContext? context;
  List<TaskBean> queue = [];
  ReceivePort receivePort = ReceivePort();
  SendPort? sendPortToChild;
  Isolate? isolate;
  TaskPersistProvider taskPersistProvider = TaskPersistProvider();
  LruMap<String, JobEntity> jobMaps = LruMap();

  Fetcher() {}

  start(String pictureSource) async {
    if (receivePort.isBroadcast) return;
    await taskPersistProvider.open();
    await taskPersistProvider.getAllAccount();
    LPrinter.d("Fetcher start");
    receivePort.listen((message) {
      try {
        IsoContactBean isoContactBean = message;
        switch (isoContactBean.state) {
          case IsoTaskState.INIT:
            sendPortToChild = isoContactBean.data;
            break;
          case IsoTaskState.PROGRESS:
            IsoProgressBean isoProgressBean = isoContactBean.data;
            var job = jobMaps[isoProgressBean.url];
            if (job != null) {
              job
                ..min = isoProgressBean.min
                ..status = 1
                ..max = isoProgressBean.total;
            } else {
              jobMaps[isoProgressBean.url] = JobEntity()
                ..status = 1
                ..min = isoProgressBean.min
                ..max = isoProgressBean.total;
            }
            break;
          case IsoTaskState.COMPLETE:
            TaskBean taskBean = isoContactBean.data;
            urlPool.remove(taskBean.url);
            if (queue.isNotEmpty) {
              queue.removeWhere((element) => element.url == taskBean.url);
              LPrinter.d("c ${queue.length}");
            }
            jobMaps.removeWhere((key, value) => key == taskBean.url);
            nextJob();
            _complete(
              taskBean.url!,
              taskBean.savePath!,
              taskBean.fileName!,
              taskBean.illusts!,
            );
            break;
          case IsoTaskState.ERROR:
            TaskBean taskBean = isoContactBean.data;
            urlPool.remove(taskBean.url);
            if (queue.isNotEmpty) {
              queue.removeWhere((element) => element.url == taskBean.url);
              LPrinter.d("c ${queue.length}");
            }
            jobMaps.removeWhere((key, value) => key == taskBean.url);
            nextJob();
            _errorD(taskBean.url!);
            break;
          default:
            break;
        }
      } catch (e) {}
    });
    isolate = await Isolate.spawn(
      entryPoint,
      SendMessage(
        receivePort.sendPort,
        pictureSource,
        appContainer.read(userSettingProvider).networkMode,
        appContainer.read(userSettingProvider).proxyUrl,
        RootIsolateToken.instance!,
      ),
      debugName: 'childIsolate',
    );
  }

  save(String url, Illusts illusts, String fileName) async {
    LPrinter.d(sendPortToChild.toString() + url);
    var taskBean = TaskBean(
      url: url,
      illusts: illusts,
      fileName: fileName,
      networkMode: appContainer.read(userSettingProvider).networkMode,
      proxyUrl: appContainer.read(userSettingProvider).proxyUrl,
      source: appContainer.read(userSettingProvider).pictureSource,
      host: appContainer.read(splashStoreProvider).host,
      savePath: (await getTemporaryDirectory()).path,
    );
    queue.add(taskBean);
    nextJob();
  }

  List<String> urlPool = [];

  bool _paused = false;
  bool get paused => _paused;

  void pause() => _paused = true;

  void resume() {
    _paused = false;
    final slots = appContainer.read(userSettingProvider).maxRunningTask;
    for (var i = 0; i < slots; i++) {
      nextJob();
    }
  }

  Future<void> deleteAll() async {
    queue.clear();
    jobMaps.clear();
    await taskPersistProvider.deleteAll();
  }

  Future<bool> deleteSavedFiles(List<TaskPersist> tasks) async {
    String pathOf(TaskPersist task) => savedFilePath(
      task.userName,
      task.userId,
      task.sanityLevel,
      task.fileName,
    );
    final urls = tasks.map((e) => e.url).toSet();
    final rows = await taskPersistProvider.getAllAccount();
    final kept = rows.where((e) => !urls.contains(e.url)).map(pathOf).toSet();
    final saved = rows
        .where((e) => urls.contains(e.url) && e.status == 2)
        .map(pathOf)
        .toSet();
    final removable = saved.difference(kept).toList();
    if (removable.isEmpty) return saved.isEmpty;
    return await DocumentPlugin.deleteFiles(removable) == saved.length;
  }

  nextJob() {
    if (_paused) return;
    if (queue.isNotEmpty &&
        urlPool.length <
            appContainer.read(userSettingProvider).maxRunningTask) {
      TaskBean? first = null;
      for (var i in queue) {
        if (!urlPool.contains(i.url)) {
          first = i;
          break;
        }
      }
      if (first == null) return;
      final userSetting = appContainer.read(userSettingProvider);
      first.networkMode = userSetting.networkMode;
      first.proxyUrl = userSetting.proxyUrl;
      first.source = userSetting.pictureSource;
      first.host = appContainer.read(splashStoreProvider).host;
      IsoContactBean isoContactBean = IsoContactBean(
        state: IsoTaskState.APPEND,
        data: first,
      );
      sendPortToChild?.send(isoContactBean);
      if (first.url != null) urlPool.add(first.url!);
    }
  }

  void stop() {
    isolate?.kill(priority: Isolate.immediate);
  }

  void reloadNetwork() {
    sendPortToChild?.send(
      IsoContactBean(
        state: IsoTaskState.RELOAD,
        data: NetworkReloadMessage(
          networkMode: appContainer.read(userSettingProvider).networkMode,
          source: appContainer.read(userSettingProvider).pictureSource,
          proxyUrl: appContainer.read(userSettingProvider).proxyUrl,
        ),
      ),
    );
  }

  Future<void> _complete(
    String url,
    String savePath,
    String fileName,
    Illusts illusts,
  ) async {
    var taskPersist = await taskPersistProvider.getAccount(url);
    if (taskPersist == null) return;
    await taskPersistProvider.update(taskPersist..status = 2);
    File file = File(savePath + Platform.pathSeparator + fileName);
    final uint8list = await file.readAsBytes();
    await appContainer
        .read(saveStoreProvider)
        .saveToGallery(uint8list, illusts, fileName);
    Toaster.downloadOk("${illusts.title} ${I18n.of(context!).saved}");
    var job = jobMaps[url];
    if (job != null) {
      job.status = 2;
    } else {
      jobMaps[url] = JobEntity()
        ..status = 2
        ..min = 1
        ..max = 1;
    }
  }

  Future<void> _errorD(String url) async {
    var taskPersist = await taskPersistProvider.getAccount(url);
    if (taskPersist == null) return;
    await taskPersistProvider.update(taskPersist..status = 3);
    HapticUtil.error();
    var job = jobMaps[url];
    if (job != null) {
      job.status = 3;
    } else {
      jobMaps[url] = JobEntity()
        ..status = 3
        ..min = 1
        ..max = 1;
    }
  }
}

class SendMessage {
  final SendPort sendPort;
  final String pictureSource;
  final NetworkMode networkMode;
  final String? proxyUrl;
  final RootIsolateToken rootIsolateToken;

  SendMessage(
    this.sendPort,
    this.pictureSource,
    this.networkMode,
    this.proxyUrl,
    this.rootIsolateToken,
  );
}

entryPoint(SendMessage message) async {
  String pictureSource = message.pictureSource;
  var currentPictureSource = pictureSource;
  var currentNetworkMode = message.networkMode;
  var currentProxyUrl = message.proxyUrl;
  RootIsolateToken rootIsolateToken = message.rootIsolateToken;
  SendPort sendPort = message.sendPort;
  LPrinter.d("entryPoint ====== $pictureSource");
  BackgroundIsolateBinaryMessenger.ensureInitialized(rootIsolateToken);
  await r.Rhttp.init();
  await Hoster.initMap();
  Hoster.dnsQueryFetcher();
  final dio = Dio();
  final client = await r.RhttpCompatibleClient.create(
    settings: PixezNetworkSettings.forImages(
      currentPictureSource,
      currentNetworkMode,
      proxyUrl: currentProxyUrl,
    ),
  );
  dio.interceptors.add(
    PixivImageSourceInterceptor(
      networkMode: () => currentNetworkMode,
      pictureSource: () => currentPictureSource,
    ),
  );
  dio.httpClientAdapter = ConversionLayerAdapter(client);
  PixivCacheManager.initialize(dio);
  ReceivePort receivePort = ReceivePort();
  sendPort.send(
    IsoContactBean(state: IsoTaskState.INIT, data: receivePort.sendPort),
  );

  receivePort.listen((message) async {
    try {
      IsoContactBean isoContactBean = message;
      if (isoContactBean.state == IsoTaskState.RELOAD) {
        final reload = isoContactBean.data as NetworkReloadMessage;
        currentNetworkMode = reload.networkMode;
        currentPictureSource = reload.source ?? PixezNetworkSettings.imageHost;
        currentProxyUrl = reload.proxyUrl;
        final newClient = await r.RhttpCompatibleClient.create(
          settings: PixezNetworkSettings.forImages(
            currentPictureSource,
            currentNetworkMode,
            proxyUrl: currentProxyUrl,
          ),
        );
        dio.httpClientAdapter = ConversionLayerAdapter(newClient);
        return;
      }
      TaskBean taskBean = isoContactBean.data;
      switch (isoContactBean.state) {
        case IsoTaskState.ERROR:
          break;
        case IsoTaskState.APPEND:
          try {
            currentPictureSource = taskBean.source ?? pictureSource;
            currentNetworkMode = taskBean.networkMode ?? message.networkMode;
            currentProxyUrl = taskBean.proxyUrl;
            print("========taskBean.savePath: ${taskBean.savePath}");
            var savePath =
                taskBean.savePath! +
                Platform.pathSeparator +
                taskBean.fileName!;
            var copied = false;
            try {
              await for (final response in pixivCacheManager!.getFileStream(
                taskBean.url!,
                headers: {
                  "referer": "https://app-api.pixiv.net/",
                  "User-Agent": "PixivIOSApp/5.8.0",
                },
                withProgress: true,
              )) {
                if (response is DownloadProgress) {
                  sendPort.send(
                    IsoContactBean(
                      state: IsoTaskState.PROGRESS,
                      data: IsoProgressBean(
                        min: response.downloaded,
                        total: response.totalSize ?? 1,
                        url: taskBean.url!,
                      ),
                    ),
                  );
                } else if (response is FileInfo) {
                  File file = File(savePath);
                  if (!file.parent.existsSync()) {
                    file.parent.createSync(recursive: true);
                  }
                  copied = false;
                  await response.file.copy(file.path);
                  copied = true;
                }
              }
            } catch (e) {
              if (!copied) rethrow;
              LPrinter.d(e);
            }
            if (!copied) throw StateError('No file received');
            sendPort.send(
              IsoContactBean(state: IsoTaskState.COMPLETE, data: taskBean),
            );
          } catch (e) {
            LPrinter.d("fetcher=======");
            LPrinter.d(e);
            sendPort.send(
              IsoContactBean(state: IsoTaskState.ERROR, data: taskBean),
            );
          }
          break;
        default:
          break;
      }
    } catch (e) {
      LPrinter.d(e);
    }
  });
}

@Riverpod(keepAlive: true)
Fetcher fetcher(Ref ref) {
  final fetcher = Fetcher();
  ref.onDispose(fetcher.stop);
  return fetcher;
}
