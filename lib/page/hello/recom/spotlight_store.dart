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
import 'package:pixez/models/spotlight_response.dart';
import 'package:pixez/network/api_client.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'spotlight_store.freezed.dart';
part 'spotlight_store.g.dart';

@freezed
abstract class SpotlightState with _$SpotlightState {
  const factory SpotlightState({@Default([]) List<SpotlightArticle> articles}) =
      _SpotlightState;
}

@Riverpod(keepAlive: true)
class SpotlightStore extends _$SpotlightStore {
  String? nextUrl;
  EasyRefreshController? controller;
  bool _lock = false;

  @override
  SpotlightState build() {
    return const SpotlightState();
  }

  Future<bool> fetch() async {
    if (_lock) return false;
    _lock = true;
    nextUrl = null;
    try {
      Response response = await apiClient.getSpotlightArticles("all");
      final result = SpotlightResponse.fromJson(response.data);
      state = SpotlightState(articles: [...result.spotlightArticles]);
      nextUrl = result.nextUrl;
      controller?.finishRefresh(IndicatorResult.success);
      return true;
    } catch (e) {
      controller?.finishRefresh(IndicatorResult.fail);
      return false;
    } finally {
      _lock = false;
    }
  }

  Future<bool> next() async {
    if (_lock) return false;
    _lock = true;
    try {
      if (nextUrl != null && nextUrl!.isNotEmpty) {
        try {
          Response response = await apiClient.getNext(nextUrl!);
          final results = SpotlightResponse.fromJson(response.data);
          nextUrl = results.nextUrl;
          state = state.copyWith(
            articles: [...state.articles, ...results.spotlightArticles],
          );
          controller?.finishLoad(
            nextUrl == null ? IndicatorResult.noMore : IndicatorResult.success,
          );
          return true;
        } catch (e) {
          controller?.finishLoad(IndicatorResult.fail);
          return false;
        }
      } else {
        controller?.finishLoad(IndicatorResult.noMore);
        return true;
      }
    } finally {
      _lock = false;
    }
  }
}
