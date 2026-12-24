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
import 'package:pixez/models/account.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'account_store.freezed.dart';
part 'account_store.g.dart';

@freezed
abstract class AccountState with _$AccountState {
  const factory AccountState({
    AccountPersist? now,
    @Default(0) int index,
    @Default([]) List<AccountPersist> accounts,
    @Default(false) bool fetching,
  }) = _AccountState;
}

@Riverpod(keepAlive: true)
class AccountStore extends _$AccountStore {
  AccountProvider accountProvider = new AccountProvider();

  @override
  AccountState build() {
    return const AccountState();
  }

  Future<void> select(int index) async {
    await Prefer.setInt('account_select_num', index);
    state = state.copyWith(now: state.accounts[index], index: index);
  }

  Future<void> deleteAll() async {
    await accountProvider.open();
    await accountProvider.deleteAll();
    state = const AccountState();
  }

  Future<void> updateSingle(AccountPersist accountPersist) async {
    await accountProvider.open();
    await accountProvider.update(accountPersist);
    await fetch();
  }

  Future<void> deleteSingle(int id) async {
    await accountProvider.open();
    await accountProvider.delete(id);
    await fetch();
  }

  Future<void> fetch() async {
    state = state.copyWith(fetching: true);
    try {
      await accountProvider.open();
      List<AccountPersist> list = await accountProvider.getAllAccount();
      await Prefer.init();
      var i = Prefer.getInt('account_select_num');
      if (list.isNotEmpty) {
        state = state.copyWith(
          accounts: list,
          index: i ?? 0,
          now: list[i ?? 0],
          fetching: false,
        );
      } else {
        state = state.copyWith(accounts: list, fetching: false);
      }
    } catch (e) {}
    state = state.copyWith(fetching: false);
  }
}
