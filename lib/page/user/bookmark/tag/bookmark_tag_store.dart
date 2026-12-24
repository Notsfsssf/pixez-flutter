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

import 'package:easy_refresh/easy_refresh.dart';
import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:pixez/models/illust_bookmark_tags_response.dart';
import 'package:pixez/network/api_client.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'bookmark_tag_store.freezed.dart';
part 'bookmark_tag_store.g.dart';

@freezed
abstract class BookMarkTagState with _$BookMarkTagState {
  const factory BookMarkTagState({
    @Default([]) List<BookmarkTag> bookmarkTags,
  }) = _BookMarkTagState;
}

@riverpod
class BookMarkTagStore extends _$BookMarkTagStore {
  EasyRefreshController? controller;
  String? nextUrl;

  @override
  BookMarkTagState build(int id, String restrict) {
    return const BookMarkTagState();
  }

  Future<void> fetch() async {
    nextUrl = null;
    try {
      var result = await apiClient.getUserBookmarkTagsIllust(
        id,
        restrict: restrict,
      );
      if (!ref.mounted) return;
      nextUrl = result.nextUrl;
      state = state.copyWith(bookmarkTags: [...result.bookmarkTags]);
      controller?.finishRefresh(IndicatorResult.success);
    } catch (e) {
      if (!ref.mounted) return;
      controller?.finishRefresh(IndicatorResult.fail);
    }
  }

  Future<void> next() async {
    if (nextUrl != null && nextUrl!.isNotEmpty) {
      try {
        final result = await apiClient.getNext(nextUrl!);
        if (!ref.mounted) return;
        var r = IllustBookmarkTagsResponse.fromJson(result.data);
        nextUrl = r.nextUrl;
        state = state.copyWith(
          bookmarkTags: [...state.bookmarkTags, ...r.bookmarkTags],
        );
        controller?.finishLoad(
          nextUrl == null ? IndicatorResult.noMore : IndicatorResult.success,
        );
      } catch (e) {
        if (!ref.mounted) return;
        controller?.finishLoad(IndicatorResult.fail);
      }
    } else {
      controller?.finishLoad(IndicatorResult.noMore);
    }
  }
}
