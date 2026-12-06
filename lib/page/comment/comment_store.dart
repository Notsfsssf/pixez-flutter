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
import 'package:pixez/models/comment_response.dart';
import 'package:pixez/network/api_client.dart';
import 'package:pixez/page/comment/comment_page.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'comment_store.freezed.dart';
part 'comment_store.g.dart';

final emojisMap = {
  '(normal)': '101.png',
  '(surprise)': '102.png',
  '(serious)': '103.png',
  '(heaven)': '104.png',
  '(happy)': '105.png',
  '(excited)': '106.png',
  '(sing)': '107.png',
  '(cry)': '108.png',
  '(normal2)': '201.png',
  '(shame2)': '202.png',
  '(love2)': '203.png',
  '(interesting2)': '204.png',
  '(blush2)': '205.png',
  '(fire2)': '206.png',
  '(angry2)': '207.png',
  '(shine2)': '208.png',
  '(panic2)': '209.png',
  '(normal3)': '301.png',
  '(satisfaction3)': '302.png',
  '(surprise3)': '303.png',
  '(smile3)': '304.png',
  '(shock3)': '305.png',
  '(gaze3)': '306.png',
  '(wink3)': '307.png',
  '(happy3)': '308.png',
  '(excited3)': '309.png',
  '(love3)': '310.png',
  '(normal4)': '401.png',
  '(surprise4)': '402.png',
  '(serious4)': '403.png',
  '(love4)': '404.png',
  '(shine4)': '405.png',
  '(sweat4)': '406.png',
  '(shame4)': '407.png',
  '(sleep4)': '408.png',
  '(heart)': '501.png',
  '(teardrop)': '502.png',
  '(star)': '503.png',
};

@freezed
abstract class CommentState with _$CommentState {
  const factory CommentState({
    @Default([]) List<Comment> comments,
    String? errorMessage,
    @Default(false) bool isEmpty,
  }) = _CommentState;
}

@riverpod
class CommentStore extends _$CommentStore {
  EasyRefreshController? controller;
  String? nextUrl;

  @override
  CommentState build(int id, int? pId, bool isReplay, CommentArtWorkType type) {
    return const CommentState();
  }

  Future<void> fetch() async {
    state = state.copyWith(errorMessage: null);
    nextUrl = null;
    try {
      Response response = type == CommentArtWorkType.ILLUST
          ? (isReplay
                ? await apiClient.getIllustCommentsReplies(pId!)
                : await apiClient.getIllustComments(id, force: true))
          : (isReplay
                ? await apiClient.getNovelCommentsReplies(pId!)
                : await apiClient.getNovelComments(id, force: true));
      if (!ref.mounted) return;
      CommentResponse commentResponse = CommentResponse.fromJson(response.data);
      nextUrl = commentResponse.nextUrl;
      state = state.copyWith(
        comments: [...commentResponse.comments],
        isEmpty: commentResponse.comments.isEmpty,
        errorMessage: null,
      );
      controller?.finishRefresh(IndicatorResult.success);
    } catch (e) {
      if (!ref.mounted) return;
      state = state.copyWith(errorMessage: e.toString());
      controller?.finishRefresh(IndicatorResult.fail);
    }
  }

  Future<void> next() async {
    if (nextUrl != null && nextUrl!.isNotEmpty) {
      try {
        Response response = await apiClient.getNext(nextUrl!);
        if (!ref.mounted) return;
        CommentResponse commentResponse = CommentResponse.fromJson(
          response.data,
        );
        nextUrl = commentResponse.nextUrl;
        state = state.copyWith(
          comments: [...state.comments, ...commentResponse.comments],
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
