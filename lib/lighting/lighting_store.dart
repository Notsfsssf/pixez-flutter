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

import 'package:dio/dio.dart';
import 'package:easy_refresh/easy_refresh.dart';
import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:pixez/models/glance_illust_persist.dart';
import 'package:pixez/models/illust.dart';
import 'package:pixez/models/recommend.dart';
import 'package:pixez/exts.dart';
import 'package:pixez/network/api_client.dart';
import 'package:pixez/store/mute_store.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'lighting_store.freezed.dart';
part 'lighting_store.g.dart';

typedef Future<Response> FutureGet();
typedef Future<Response> FutureRefreshGet(bool force);

abstract class LightSource {
  String? glanceKey;
}

class ApiSource extends LightSource {
  FutureGet futureGet;

  String? g;

  ApiSource({required this.futureGet}) : super();

  Future<Response> fetch() {
    return futureGet();
  }
}

class ApiForceSource extends LightSource {
  FutureRefreshGet futureGet;

  ApiForceSource({required this.futureGet, String? glanceKey = null})
    : super() {
    this.glanceKey = glanceKey;
  }

  Future<Response> fetch(bool force) {
    return futureGet(force);
  }
}

@freezed
abstract class LightingState with _$LightingState {
  const factory LightingState({
    @Default([]) List<Illusts> iStores,
    @Default(false) bool refreshing,
    String? errorMessage,
  }) = _LightingState;
}

/// Feed controller for a paged illust grid. Pages own a stable [tag] key and
/// hand the actual request closures over via [bind]/[update].
@riverpod
class LightingStore extends _$LightingStore {
  LightSource? _source;
  String? nextUrl;
  String? portal;
  bool _lock = false;
  EasyRefreshController? easyRefreshController;
  final GlanceIllustPersistProvider glanceIllustPersistProvider =
      GlanceIllustPersistProvider();

  @override
  LightingState build(String tag) {
    return const LightingState();
  }

  bool okForUser(Illusts illust) {
    final mute = ref.read(muteStoreProvider);
    for (var t in mute.banTags) {
      for (var f in illust.tags) {
        if (f.name == t.name) return false;
      }
    }
    for (var j in mute.banUserIds) {
      if (j.userId == illust.user.id.toString()) {
        return false;
      }
    }
    for (var i in mute.banillusts)
      if (illust.id == i.id) {
        return false;
      }
    return true;
  }

  Future<bool> bind(LightSource source, {String? portal}) {
    _source = source;
    this.portal = portal;
    return fetch();
  }

  Future<bool> fetch({String? url, bool force = false}) async {
    final source = _source;
    if (_lock || source == null) return false;
    _lock = true;
    nextUrl = null;
    state = state.copyWith(errorMessage: null, refreshing: true);
    try {
      Response? result = null;
      if (source is ApiSource) {
        result = await source.fetch();
      } else if (source is ApiForceSource) {
        result = await source.fetch(force);
      }
      if (!ref.mounted) return false;

      Recommend recommend = Recommend.fromJson(result!.data);
      nextUrl = recommend.nextUrl;
      state = state.copyWith(
        iStores: [...recommend.illusts],
        refreshing: false,
      );
      String? glanceKey = source.glanceKey;
      if (glanceKey != null && glanceKey.isNotEmpty) {
        await glanceIllustPersistProvider.open();
        await glanceIllustPersistProvider.insertAll(
          recommend.illusts
              .where((element) => !element.hateByUser(includeR18Setting: true))
              .toGlancePersist(
                glanceKey,
                DateTime.now().microsecondsSinceEpoch,
              ),
        );
        if (!ref.mounted) return false;
      }
      easyRefreshController?.finishRefresh(IndicatorResult.success);
      return true;
    } catch (e) {
      if (!ref.mounted) return false;
      state = state.copyWith(refreshing: false, errorMessage: e.toString());
      easyRefreshController?.finishRefresh(IndicatorResult.fail);
      return false;
    } finally {
      _lock = false;
    }
  }

  Future<bool> update(LightSource futureGet) async {
    _source = futureGet;
    return fetch();
  }

  Future<bool> fetchNext() async {
    if (_lock) return false;
    _lock = true;
    state = state.copyWith(errorMessage: null);
    try {
      if (nextUrl != null && nextUrl!.isNotEmpty) {
        Response result = await apiClient.getNext(nextUrl!);
        if (!ref.mounted) return false;
        Recommend recommend = Recommend.fromJson(result.data);
        nextUrl = recommend.nextUrl;
        var map = recommend.illusts;
        if (portal == "new") {
          final iterable = state.iStores.map((element) => element.id);
          map = map.where((element) => !iterable.contains(element.id)).toList();
        }
        state = state.copyWith(iStores: [...state.iStores, ...map]);
        easyRefreshController?.finishLoad(IndicatorResult.success);
      } else {
        easyRefreshController?.finishLoad(IndicatorResult.noMore);
      }
      return true;
    } catch (e) {
      if (!ref.mounted) return false;
      easyRefreshController?.finishLoad(IndicatorResult.fail);
      return false;
    } finally {
      _lock = false;
    }
  }
}
