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
import 'package:pixez/models/user_preview.dart';
import 'package:pixez/network/api_client.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'recom_user_store.freezed.dart';
part 'recom_user_store.g.dart';

@freezed
abstract class RecomUserState with _$RecomUserState {
  const factory RecomUserState({@Default([]) List<UserPreviews> users}) =
      _RecomUserState;
}

@Riverpod(keepAlive: true)
class RecomUserStore extends _$RecomUserStore {
  String? nextUrl;
  EasyRefreshController? controller;

  @override
  RecomUserState build() {
    return const RecomUserState();
  }

  Future<void> fetch() async {
    nextUrl = null;
    try {
      final result = await apiClient.getUserRecommended();
      final response = UserPreviewsResponse.fromJson(result.data);
      nextUrl = response.next_url;
      state = RecomUserState(users: [...response.user_previews]);
      controller?.finishRefresh(IndicatorResult.success);
    } catch (e) {
      controller?.finishRefresh(IndicatorResult.fail);
    }
  }

  Future<void> next() async {
    try {
      if (nextUrl != null && nextUrl!.isNotEmpty) {
        final result = await apiClient.getNext(nextUrl!);
        final response = UserPreviewsResponse.fromJson(result.data);
        nextUrl = response.next_url;
        state = state.copyWith(
          users: [...state.users, ...response.user_previews],
        );
        controller?.finishLoad(IndicatorResult.success);
      } else {
        controller?.finishLoad(IndicatorResult.noMore);
      }
    } catch (e) {
      controller?.finishLoad(IndicatorResult.fail);
    }
  }
}
