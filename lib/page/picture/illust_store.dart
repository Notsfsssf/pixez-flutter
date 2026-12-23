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

import 'dart:async';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:pixez/models/error_message.dart';
import 'package:pixez/models/illust.dart';
import 'package:pixez/models/illust_series_detail.dart';
import 'package:pixez/network/api_client.dart';
import 'package:pixez/page/history/history_store.dart';
import 'package:pixez/store/user_setting.dart';
import 'package:pixez/utils/haptic_util.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'illust_store.freezed.dart';
part 'illust_store.g.dart';

@freezed
abstract class IllustStoreState with _$IllustStoreState {
  const factory IllustStoreState({
    Illusts? illusts,
    @Default(false) bool isBookmark,
    String? errorMessage,
    @Default(0) int state,
    @Default(false) bool captionFetchError,
    @Default(false) bool captionFetching,
    IllustSeriesDetailResponse? illustSeriesDetailResponse,
  }) = _IllustStoreState;
}

/// Per-illust detail state. The [illusts] argument seeds the provider with
/// data the caller already holds (list items); pass null to fetch by id only.
@riverpod
class IllustStore extends _$IllustStore {
  @override
  IllustStoreState build(int id, Illusts? illusts) {
    final bookmarked = illusts?.isBookmarked ?? false;
    return IllustStoreState(
      illusts: illusts,
      isBookmark: bookmarked,
      state: bookmarked ? 2 : 0,
    );
  }

  Future<void> fetch() async {
    final visitTime = DateTime.now().millisecondsSinceEpoch;
    state = state.copyWith(errorMessage: null);
    final illusts = state.illusts;
    if (illusts == null || illusts.caption.isEmpty) {
      final captionEmtpyCase = illusts != null && illusts.caption.isEmpty;
      if (captionEmtpyCase) {
        state = state.copyWith(captionFetching: true);
      }
      try {
        Response response = await apiClient.getIllustDetail(id);
        if (!ref.mounted) return;
        final result = Illusts.fromJson(response.data['illust']);
        state = state.copyWith(
          illusts: result,
          isBookmark: result.isBookmarked,
          state: result.isBookmarked ? 2 : 0,
          captionFetching: false,
        );
      } on DioException catch (e) {
        if (!ref.mounted) return;
        state = state.copyWith(captionFetching: false);
        if (captionEmtpyCase) {
          state = state.copyWith(captionFetchError: true);
        } else {
          if (e.response != null) {
            if (e.response!.statusCode == HttpStatus.notFound) {
              state = state.copyWith(errorMessage: '404 Not Found');
              return;
            }
            try {
              state = state.copyWith(
                errorMessage: ErrorMessage.fromJson(e.response!.data)
                    .error
                    .message,
              );
            } catch (e) {
              state = state.copyWith(errorMessage: e.toString());
            }
          } else {
            state = state.copyWith(errorMessage: e.toString());
          }
        }
      }
    }
    final current = state.illusts;
    if (current != null) {
      unawaited(ref.read(historyProvider).recordIllust(current, visitTime));
    }
    if (current?.series != null && state.illustSeriesDetailResponse == null) {
      try {
        Response response = await apiClient.illustSeriesIllust(id);
        if (!ref.mounted) return;
        final result = IllustSeriesDetailResponse.fromJson(response.data);
        state = state.copyWith(illustSeriesDetailResponse: result);
      } catch (e) {
        print(e);
      }
    }
  }

  Future<bool> followAfterStar() async {
    final illusts = state.illusts;
    try {
      if (!(illusts!.user.isFollowed ?? false)) {
        await apiClient.postFollowUser(illusts.user.id, "public");
        if (!ref.mounted) return false;
        illusts.user.isFollowed = true;
        return true;
      }
    } catch (e) {}
    return false;
  }

  List<String>? _autoTagsWhenStar() {
    final illusts = state.illusts;
    if (!ref.read(userSettingProvider).autoTagWhenStar || illusts == null) {
      return null;
    }
    final filters = [RegExp(r"\d+users入り")];
    return illusts.tags
        .map((tag) => tag.name)
        .where((tag) => !filters.any((regex) => regex.hasMatch(tag)))
        .toList();
  }

  Future<bool> star({
    String restrict = 'public',
    List<String>? tags,
    bool force = false,
  }) async {
    final illusts = state.illusts;
    if (illusts == null) return false;
    state = state.copyWith(state: 1);
    if (force || !illusts.isBookmarked) {
      try {
        await apiClient.postLikeIllust(
          illusts.id,
          restrict,
          tags ?? _autoTagsWhenStar(),
        );
        if (!ref.mounted) return false;
        illusts.isBookmarked = true;
        state = state.copyWith(isBookmark: true, state: 2);
        HapticUtil.medium();
        return true;
      } catch (e) {}
    } else {
      try {
        await apiClient.postUnLikeIllust(illusts.id);
        if (!ref.mounted) return false;
        illusts.isBookmarked = false;
        state = state.copyWith(isBookmark: false, state: 0);
        HapticUtil.light();
        return false;
      } catch (e) {}
    }
    if (!ref.mounted) return false;
    state = state.copyWith(
      state: illusts.isBookmarked ? 2 : 0,
      isBookmark: illusts.isBookmarked,
    );
    return illusts.isBookmarked;
  }
}
