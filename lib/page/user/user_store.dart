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
import 'package:pixez/models/illust.dart';
import 'package:pixez/models/user_detail.dart';
import 'package:pixez/network/api_client.dart';
import 'package:pixez/page/history/history_store.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'user_store.freezed.dart';
part 'user_store.g.dart';

@freezed
abstract class UserState with _$UserState {
  const factory UserState({
    UserDetail? userDetail,
    User? user,
    @Default(false) bool isFollow,
    @Default(0) int value,
    String? errorMessage,
  }) = _UserState;
}

@riverpod
class UserStore extends _$UserStore {
  @override
  UserState build(int id, User? user) {
    return UserState(user: user, isFollow: user?.isFollowed ?? false);
  }

  Future<void> followWithRestrict(bool follow, String restrict) async {
    try {
      if (!follow) {
        await apiClient.postUnFollowUser(id);
        if (!ref.mounted) return;
        state.userDetail?.user.isFollowed = false;
        state.user?.isFollowed = false;
        state = state.copyWith(isFollow: false);
      } else {
        await apiClient.postUserFollowAdd(id, restrict);
        if (!ref.mounted) return;
        state.userDetail?.user.isFollowed = true;
        state.user?.isFollowed = true;
        state = state.copyWith(isFollow: true);
      }
    } on DioException catch (e) {
      if (e.response != null &&
          e.response!.statusCode == HttpStatus.badRequest) {}
    }
  }

  Future<void> follow({bool needPrivate = false}) async {
    if (state.user!.isFollowed!) {
      try {
        await apiClient.postUnFollowUser(id);
        if (!ref.mounted) return;
        state.userDetail?.user.isFollowed = false;
        state.user?.isFollowed = false;
        state = state.copyWith(isFollow: false);
      } on DioException catch (e) {
        if (e.response != null &&
            e.response!.statusCode == HttpStatus.badRequest) {}
      }
      return;
    }
    if (needPrivate) {
      try {
        await apiClient.postFollowUser(id, 'private');
        if (!ref.mounted) return;
        state.userDetail?.user.isFollowed = true;
        state.user?.isFollowed = true;
        state = state.copyWith(isFollow: true);
      } on DioException catch (e) {
        if (e.response != null &&
            e.response!.statusCode == HttpStatus.badRequest) {}
      }
    } else {
      try {
        await apiClient.postFollowUser(id, 'public');
        if (!ref.mounted) return;
        state.userDetail?.user.isFollowed = true;
        state.user?.isFollowed = true;
        state = state.copyWith(isFollow: true);
      } on DioException catch (e) {
        if (e.response != null &&
            e.response!.statusCode == HttpStatus.badRequest) {}
      }
    }
  }

  Future<void> firstFetch() async {
    final visitTime = DateTime.now().millisecondsSinceEpoch;
    try {
      state = state.copyWith(errorMessage: null);
      Response response = await apiClient.getUser(id);
      if (!ref.mounted) return;
      UserDetail userDetail = UserDetail.fromJson(response.data);
      state.user?.isFollowed = userDetail.user.isFollowed;
      state = state.copyWith(
        userDetail: userDetail,
        user: userDetail.user,
        isFollow: userDetail.user.isFollowed ?? false,
      );
      unawaited(
        ref.read(historyProvider).recordArtist(userDetail.user, visitTime),
      );
    } on DioException catch (e) {
      if (!ref.mounted) return;
      if (e.response != null && e.response!.statusCode == HttpStatus.notFound) {
        state = state.copyWith(errorMessage: '404');
      } else {
        state = state.copyWith(errorMessage: e.toString());
      }
    }
  }
}
