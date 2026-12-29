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
import 'package:pixez/lighting/client_popular_sort.dart';
import 'package:pixez/network/api_client.dart';
import 'package:pixez/store/mute_store.dart';
import 'package:bot_toast/bot_toast.dart';
import 'package:pixez/i18n.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'lighting_store.freezed.dart';
part 'lighting_store.g.dart';

typedef Future<Response> FutureGet();
typedef Future<Response> FutureRefreshGet(bool force);
typedef NextPageLoader = Future<Response> Function(String url);

abstract class LightSource {
  String? glanceKey;

  /// When set, the store pages in the API's order, accumulates up to
  /// [ClientSortSpec.targetCount] works and ranks them locally
  /// (pixiv's popular order without premium; see client_popular_sort.dart).
  ClientSortSpec? clientSort;

  /// Test seam for follow-up pages; defaults to [ApiClient.getNext].
  NextPageLoader? nextLoader;
}

class ApiSource extends LightSource {
  FutureGet futureGet;

  String? g;

  ApiSource({
    required this.futureGet,
    ClientSortSpec? clientSort,
    NextPageLoader? nextLoader,
  }) : super() {
    this.clientSort = clientSort;
    this.nextLoader = nextLoader;
  }

  Future<Response> fetch() {
    return futureGet();
  }
}

class ApiForceSource extends LightSource {
  FutureRefreshGet futureGet;

  ApiForceSource({
    required this.futureGet,
    String? glanceKey = null,
    ClientSortSpec? clientSort,
    NextPageLoader? nextLoader,
  }) : super() {
    this.glanceKey = glanceKey;
    this.clientSort = clientSort;
    this.nextLoader = nextLoader;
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
    @Default(false) bool scanning,
    @Default(0) int scannedCount,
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
  int _scanGeneration = 0;
  bool _scanAbort = false;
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
    final gen = ++_scanGeneration;
    _scanAbort = false;
    nextUrl = null;
    state = state.copyWith(
      errorMessage: null,
      refreshing: true,
      scanning: false,
      scannedCount: 0,
    );
    try {
      Response? result = null;
      if (source is ApiSource) {
        result = await source.fetch();
      } else if (source is ApiForceSource) {
        result = await source.fetch(force);
      }
      if (!ref.mounted) return false;
      // A superseding fetch may have taken over while this first page was in
      // flight; its owner writes the state, not us.
      if (_scanGeneration != gen) return false;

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
      // Cooperate with superseding fetches: a scan holds no lock while it
      // pages on, so changing the sort or pulling to refresh mid-scan starts
      // a new generation instead of silently returning false. The banner
      // (state.scanning) keeps bottom-triggered load-more out of the window.
      _lock = false;
      await _runClientSort(gen, source);
      return true;
    } catch (e) {
      if (!ref.mounted) return false;
      state = state.copyWith(
        refreshing: false,
        scanning: false,
        errorMessage: e.toString(),
      );
      easyRefreshController?.finishRefresh(IndicatorResult.fail);
      return false;
    } finally {
      // Only the newest generation owns the lock: a scan releases it on
      // purpose, so a superseded fetch must not clear its successor's hold.
      if (_scanGeneration == gen) _lock = false;
    }
  }

  Future<Response> _getNext(String url) =>
      (_source?.nextLoader ?? apiClient.getNext)(url);

  /// A [finishScan] request (the grid's "show now") ends the loop; works from
  /// an already in-flight page are discarded.
  void finishScan() {
    _scanAbort = true;
  }

  /// Client-side popular sort: keep paging in the API's (date) order until the
  /// scan window is filled or the list runs out, ranking the accumulated works
  /// locally. The loop intentionally does not hold [_lock]: a superseding
  /// fetch/update (new sort, filter change, pull-to-refresh) bumps
  /// [_scanGeneration], and the generation check drops this scan's in-flight
  /// page instead of polluting the new owner's state.
  Future<void> _runClientSort(int gen, LightSource source) async {
    final spec = source.clientSort;
    if (spec == null) return;
    if (state.errorMessage != null) return;
    state = state.copyWith(scanning: true, scannedCount: state.iStores.length);
    final loader = source.nextLoader ?? apiClient.getNext;
    bool scanAborted() => _scanAbort || _scanGeneration != gen || !ref.mounted;
    var truncated = false;
    var stalled = 0;
    while (_scanGeneration == gen &&
        !_scanAbort &&
        nextUrl != null &&
        nextUrl!.isNotEmpty &&
        (spec.targetCount < 0 || state.iStores.length < spec.targetCount)) {
      final before = state.iStores.length;
      Response? result;
      Recommend recommend;
      try {
        result = await scanNextPage(loader, nextUrl!, aborted: scanAborted);
        if (result == null) {
          truncated = true;
          break;
        }
        recommend = Recommend.fromJson(result.data);
      } catch (e) {
        // A failed or corrupt scan page simply cuts the ranking window short.
        print(e);
        truncated = true;
        break;
      }
      if (!ref.mounted || _scanGeneration != gen) return; // superseded
      if (_scanAbort) break; // show now: rank what we have
      nextUrl = recommend.nextUrl;
      final seen = state.iStores.map((e) => e.id).toSet();
      final merged = [
        ...state.iStores,
        ...recommend.illusts.where((e) => seen.add(e.id)),
      ];
      state = state.copyWith(iStores: merged, scannedCount: merged.length);
      // pixiv throttles repeated searches with empty result pages that still
      // carry a next_url: stop instead of burning requests on a stalled scan.
      stalled = merged.length == before ? stalled + 1 : 0;
      if (stalled >= 2) {
        truncated = true;
        break;
      }
    }
    if (_scanGeneration == gen && ref.mounted) {
      state = state.copyWith(
        iStores: sortIllustsClient(state.iStores, spec.metric),
        scanning: false,
      );
      if (truncated && !_scanAbort) _notifyScanTruncated();
    }
  }

  void _notifyScanTruncated() {
    final ctx = I18n.context;
    if (ctx != null) {
      BotToast.showText(text: I18n.of(ctx).scan_stopped_early);
    }
  }

  Future<bool> update(LightSource futureGet) async {
    _source = futureGet;
    return fetch();
  }

  Future<bool> fetchNext() async {
    if (_lock) return false;
    if (state.scanning) return false; // the scan owns the window
    _lock = true;
    state = state.copyWith(errorMessage: null);
    try {
      if (nextUrl != null && nextUrl!.isNotEmpty) {
        Response result = await _getNext(nextUrl!);
        if (!ref.mounted) return false;
        Recommend recommend = Recommend.fromJson(result.data);
        nextUrl = recommend.nextUrl;
        var map = recommend.illusts;
        if (portal == "new") {
          final iterable = state.iStores.map((element) => element.id);
          map = map.where((element) => !iterable.contains(element.id)).toList();
        }
        final spec = _source?.clientSort;
        if (spec != null) {
          // Client-ranked feed: pages arrive in date order, so drop works the
          // scan window already holds and re-rank the full list.
          final seen = state.iStores.map((e) => e.id).toSet();
          map = map.where((e) => seen.add(e.id)).toList();
        }
        final merged = [...state.iStores, ...map];
        state = state.copyWith(
          iStores: spec == null
              ? merged
              : sortIllustsClient(merged, spec.metric),
        );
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
