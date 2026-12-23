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
  bool _fetchingDns = false;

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

  bool get _needsDns {
    final setting = ref.read(userSettingProvider);
    return setting.needsCompatibleDnsFetch &&
        setting.pictureSource == ImageHost &&
        state.host == ImageHost &&
        state.helloWord != OK_TEXT;
  }

  Future<void> maybeFetch() async {
    if (_fetchingDns || !_needsDns) return;
    _fetchingDns = true;
    try {
      await Hoster.dnsQueryAll();
    } catch (_) {
      // Fall back to the last known address.
    } finally {
      _fetchingDns = false;
    }
    if (ref.mounted && _needsDns) {
      state = state.copyWith(host: Hoster.iPximgNet(), helloWord: OK_TEXT);
    }
  }

  void setHost(String value) {
    if (value == ImageHost) {
      state = state.copyWith(host: value, helloWord: ' w(ﾟДﾟ)w ');
      maybeFetch();
    } else {
      state = state.copyWith(host: value);
    }
  }
}
