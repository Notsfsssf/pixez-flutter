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

import 'package:bot_toast/bot_toast.dart';
import 'package:dio/dio.dart';
import 'package:pixez/i18n.dart';
import 'package:easy_refresh/easy_refresh.dart';
import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:pixez/lighting/client_popular_sort.dart';
import 'package:pixez/lighting/lighting_store.dart';
import 'package:pixez/models/novel_recom_response.dart';
import 'package:pixez/network/api_client.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'novel_lighting_store.freezed.dart';
part 'novel_lighting_store.g.dart';

@freezed
abstract class NovelLightingState with _$NovelLightingState {
  const factory NovelLightingState({
    @Default([]) List<Novel> novels,
    @Default(false) bool scanning,
    @Default(0) int scannedCount,
    String? errorMessage,
  }) = _NovelLightingState;
}

@riverpod
class NovelLightingStore extends _$NovelLightingStore {
  FutureGet? _source;
  EasyRefreshController? controller;
  String? nextUrl;
  ClientSortSpec? _clientSort;
  NextPageLoader? _nextLoader;
  int _scanGeneration = 0;
  bool _scanAbort = false;

  @override
  NovelLightingState build(String tag) {
    return const NovelLightingState();
  }

  Future<void> bind(
    FutureGet source, {
    EasyRefreshController? controller,
    ClientSortSpec? clientSort,
    NextPageLoader? nextLoader,
  }) async {
    _source = source;
    this.controller = controller;
    _clientSort = clientSort;
    _nextLoader = nextLoader;
    await fetch();
  }

  Future<void> fetch() async {
    final source = _source;
    if (source == null) return;
    final gen = ++_scanGeneration;
    _scanAbort = false;
    nextUrl = null;
    state = state.copyWith(
      errorMessage: null,
      scanning: false,
      scannedCount: 0,
    );
    try {
      Response response = await source();
      if (!ref.mounted) return;
      // A superseding bind/fetch may have taken over while this first page was
      // in flight; its owner writes the state, not us.
      if (_scanGeneration != gen) return;
      NovelRecomResponse novelRecomResponse = NovelRecomResponse.fromJson(
        response.data,
      );
      nextUrl = novelRecomResponse.nextUrl;
      final novel = novelRecomResponse.novels;
      state = state.copyWith(novels: [...novel], errorMessage: null);
      controller?.finishRefresh(IndicatorResult.success);
    } catch (e) {
      if (!ref.mounted) return;
      print(e);
      state = state.copyWith(errorMessage: e.toString(), scanning: false);
      controller?.finishRefresh(IndicatorResult.fail);
      return;
    }
    await _runClientSort(gen);
  }

  /// A [finishScan] request (the list's "show now") ends the loop; works from
  /// an already in-flight page are discarded.
  void finishScan() {
    _scanAbort = true;
  }

  /// Client-side popular sort (see LightingStore._runClientSort): page in the
  /// API's (date) order until the scan window is filled or the list runs out,
  /// then rank locally. No lock is held mid-scan; a superseding bind/fetch
  /// bumps [_scanGeneration] and this loop drops its in-flight page.
  Future<void> _runClientSort(int gen) async {
    final spec = _clientSort;
    if (spec == null) return;
    if (state.errorMessage != null) return;
    state = state.copyWith(scanning: true, scannedCount: state.novels.length);
    final loader = _nextLoader ?? apiClient.getNext;
    bool scanAborted() => _scanAbort || _scanGeneration != gen || !ref.mounted;
    var truncated = false;
    var stalled = 0;
    while (_scanGeneration == gen &&
        !_scanAbort &&
        nextUrl != null &&
        nextUrl!.isNotEmpty &&
        (spec.targetCount < 0 || state.novels.length < spec.targetCount)) {
      final before = state.novels.length;
      Response? result;
      NovelRecomResponse novelRecomResponse;
      try {
        result = await scanNextPage(loader, nextUrl!, aborted: scanAborted);
        if (result == null) {
          truncated = true;
          break;
        }
        novelRecomResponse = NovelRecomResponse.fromJson(result.data);
      } catch (e) {
        // A failed or corrupt scan page simply cuts the ranking window short.
        print(e);
        truncated = true;
        break;
      }
      if (!ref.mounted || _scanGeneration != gen) return; // superseded
      if (_scanAbort) break; // show now: rank what we have
      nextUrl = novelRecomResponse.nextUrl;
      final seen = state.novels.map((e) => e.id).toSet();
      final merged = [
        ...state.novels,
        ...novelRecomResponse.novels.where((e) => seen.add(e.id)),
      ];
      state = state.copyWith(novels: merged, scannedCount: merged.length);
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
        novels: sortNovelsClient(state.novels, spec.metric),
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

  Future<void> next() async {
    if (state.scanning) return; // the scan owns the window
    if (nextUrl != null && nextUrl!.isNotEmpty) {
      try {
        Response response = await (_nextLoader ?? apiClient.getNext)(nextUrl!);
        if (!ref.mounted) return;
        NovelRecomResponse novelRecomResponse = NovelRecomResponse.fromJson(
          response.data,
        );
        nextUrl = novelRecomResponse.nextUrl;
        var novel = novelRecomResponse.novels;
        final spec = _clientSort;
        if (spec != null) {
          // Client-ranked feed: pages arrive in date order, so drop novels the
          // scan window already holds and re-rank the full list.
          final seen = state.novels.map((e) => e.id).toSet();
          novel = novel.where((e) => seen.add(e.id)).toList();
        }
        final merged = [...state.novels, ...novel];
        state = state.copyWith(
          novels: spec == null ? merged : sortNovelsClient(merged, spec.metric),
        );
        controller?.finishLoad(IndicatorResult.success);
      } catch (e) {
        if (!ref.mounted) return;
        controller?.finishLoad(IndicatorResult.fail);
      }
    } else {
      controller?.finishLoad(IndicatorResult.noMore);
    }
  }
}
