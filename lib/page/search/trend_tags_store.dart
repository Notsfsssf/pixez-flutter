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
import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:pixez/models/ban_tag.dart';
import 'package:pixez/models/trend_tags.dart';
import 'package:pixez/network/api_client.dart';
import 'package:pixez/store/mute_store.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'trend_tags_store.freezed.dart';
part 'trend_tags_store.g.dart';

@freezed
abstract class TrendTagsState with _$TrendTagsState {
  const factory TrendTagsState({
    @Default([]) List<TrendTags> trendTags,
    @Default([]) List<TrendTags> visibleTrendTags,
  }) = _TrendTagsState;
}

@riverpod
class TrendTagsStore extends _$TrendTagsStore {
  @override
  TrendTagsState build() {
    return const TrendTagsState();
  }

  Future<void> fetch() async {
    try {
      Response response = await apiClient.getIllustTrendTags();
      if (!ref.mounted) return;
      TrendingTag trendingTag = TrendingTag.fromJson(response.data);
      final trendTags = trendingTag.trend_tags.toList();
      // Trend tags without the ones muted by the user.
      final visibleTrendTags = trendTags
          .where(
            (tag) => !ref
                .read(muteStoreProvider)
                .banTags
                .any((ban) => ban.isRegexMatch(tag.tag)),
          )
          .toList();
      state = state.copyWith(
        trendTags: trendTags,
        visibleTrendTags: visibleTrendTags,
      );
    } catch (e) {
      print(e);
    }
  }
}
