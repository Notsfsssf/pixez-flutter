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
import 'package:pixez/er/prefer.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'rank_store.freezed.dart';
part 'rank_store.g.dart';

@freezed
abstract class RankState with _$RankState {
  const factory RankState({
    @Default([]) List<String> modeList,
    @Default(false) bool inChoice,
  }) = _RankState;
}

@Riverpod(keepAlive: true)
class RankStore extends _$RankStore {
  static const MODE_LIST = 'mode_list';
  List<String> intialModeList = [
    "day",
    "day_male",
    "day_female",
    "week_original",
    "week_rookie",
    "week",
    "month",
    "day_ai",
    "day_r18_ai",
    "day_r18",
    "day_male_r18",
    "day_female_r18",
    "week_r18",
    "week_r18g",
  ];

  @override
  RankState build() {
    return const RankState();
  }

  Future<void> reset() async {
    await Prefer.remove(MODE_LIST);
    state = state.copyWith(modeList: [], inChoice: true);
  }

  void setInChoice(bool v) {
    state = state.copyWith(inChoice: v);
  }

  Future<void> init() async {
    var list = Prefer.getStringList(MODE_LIST) ?? [];
    state = state.copyWith(modeList: list);
  }

  Future<void> saveChange(Map<int, bool> selectMap) async {
    List<String> saveList = [];
    selectMap.forEach((s, b) {
      if (b) saveList.add(intialModeList[s]);
    });
    await Prefer.setStringList(MODE_LIST, saveList);
    state = state.copyWith(modeList: saveList);
  }
}
