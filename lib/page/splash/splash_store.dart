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
import 'package:pixez/component/pixiv_image.dart';
import 'package:pixez/er/hoster.dart';
import 'package:pixez/models/onezero_response.dart';
import 'package:pixez/store/user_setting.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'splash_store.freezed.dart';
part 'splash_store.g.dart';

@freezed
abstract class SplashState with _$SplashState {
  const factory SplashState({
    @Default("= w =") String helloWord,
    @Default(ImageHost) String host,
    OnezeroResponse? onezeroResponse,
  }) = _SplashState;
}

@Riverpod(keepAlive: true)
class SplashStore extends _$SplashStore {
  static const String OK_TEXT = '♪^∀^●)ノ';

  @override
  SplashState build() {
    return const SplashState();
  }

  Future<void> hello() async {
    maybeFetch();
    Future.delayed(Duration(seconds: 2), () {
      state = state.copyWith(helloWord: 'w(ﾟДﾟ)w');
    });
  }

  void maybeFetch() {
    if (!ref.read(userSettingProvider).needsCompatibleDnsFetch ||
        state.helloWord == OK_TEXT)
      return;
    fetch();
  }

  Future<void> fetch() async {
    if (state.helloWord == OK_TEXT ||
        state.host != ImageHost ||
        !ref.read(userSettingProvider).needsCompatibleDnsFetch ||
        ref.read(userSettingProvider).pictureSource != ImageHost)
      return;
    try {
      await Hoster.dnsQueryAll();
    } catch (e) {}
    state = state.copyWith(host: Hoster.iPximgNet(), helloWord: OK_TEXT);
  }

  void setHost(String value) {
    state = state.copyWith(host: value);
    if (state.host == ImageHost) {
      state = state.copyWith(helloWord: ' w(ﾟДﾟ)w ');
      maybeFetch();
    }
  }
}
