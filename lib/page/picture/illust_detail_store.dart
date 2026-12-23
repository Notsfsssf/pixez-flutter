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

import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:pixez/models/illust.dart';
import 'package:pixez/network/api_client.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'illust_detail_store.freezed.dart';
part 'illust_detail_store.g.dart';

@freezed
abstract class IllustDetailState with _$IllustDetailState {
  const factory IllustDetailState({@Default(false) bool isFollow}) =
      _IllustDetailState;
}

@riverpod
class IllustDetailStore extends _$IllustDetailStore {
  @override
  IllustDetailState build(Illusts illust) {
    return IllustDetailState(isFollow: illust.user.isFollowed ?? false);
  }

  Future<void> followUser() async {
    try {
      if (illust.user.isFollowed ?? false) {
        await apiClient.postUnFollowUser(illust.user.id);
        if (!ref.mounted) return;
        illust.user.isFollowed = false;
        state = state.copyWith(isFollow: false);
      } else {
        await apiClient.postFollowUser(illust.user.id, 'public');
        if (!ref.mounted) return;
        illust.user.isFollowed = true;
        state = state.copyWith(isFollow: true);
      }
    } catch (e) {}
  }
}
