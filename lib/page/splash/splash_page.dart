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

import 'package:material_ui/material_ui.dart';
import 'package:flutter/scheduler.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:pixez/er/leader.dart';
import 'package:pixez/lighting/lighting_store.dart';
import 'package:pixez/network/api_client.dart';
import 'package:pixez/network/oauth_client.dart';
import 'package:pixez/page/splash/splash_store.dart';
import 'package:pixez/store/account_store.dart';
import 'package:pixez/store/user_setting.dart';

class SplashPage extends ConsumerStatefulWidget {
  @override
  _SplashPageState createState() => _SplashPageState();
}

class _SplashPageState extends ConsumerState<SplashPage>
    with SingleTickerProviderStateMixin {
  late final String _tag = '${identityHashCode(this)}';
  late AnimationController controller;

  @override
  void initState() {
    if (ref.read(accountStoreProvider).now != null) {
      Future.microtask(
        () => ref
            .read(lightingStoreProvider(_tag).notifier)
            .bind(ApiSource(futureGet: () => apiClient.getRecommend())),
      );
    }
    controller = AnimationController(
      duration: Duration(seconds: 2),
      vsync: this,
    );
    initMethod();
    super.initState();
    controller.forward();
  }

  bool isPush = false;

  initMethod() {
    if (ref.read(userSettingProvider).needsCompatibleDnsFetch) {
      //ugly,consider refactor with other state management
      ref.listenManual(
        userSettingProvider.select((s) => s.needsCompatibleDnsFetch),
        (previous, next) {
          if (!next) {
            apiClient.httpClient.options.baseUrl =
                'https://${ApiClient.BASE_API_URL_HOST}';
            oAuthClient.httpClient.options.baseUrl =
                'https://${OAuthClient.BASE_OAUTH_URL_HOST}';
            Leader.pushUntilHome(context);
            isPush = true;
          }
        },
      );
    } else {
      Future.delayed(Duration(microseconds: 100), () {
        apiClient.httpClient.options.baseUrl =
            'https://${ApiClient.BASE_API_URL_HOST}';
        oAuthClient.httpClient.options.baseUrl =
            'https://${OAuthClient.BASE_OAUTH_URL_HOST}';
        Leader.pushUntilHome(context);
        isPush = true;
      });
    }
    ref.listenManual(splashStoreProvider.select((s) => s.helloWord), (
      previous,
      next,
    ) {
      if (mounted && !isPush) {
        Leader.pushUntilHome(context);
        isPush = true;
      }
    });
    ref.read(splashStoreProvider.notifier).hello();
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final helloWord = ref.watch(splashStoreProvider.select((s) => s.helloWord));
    final brightness =
        SchedulerBinding.instance.platformDispatcher.platformBrightness;
    return Scaffold(
      backgroundColor: brightness == Brightness.dark
          ? Colors.black
          : Colors.white,
      body: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        mainAxisSize: MainAxisSize.max,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          RotationTransition(
            child: Image.asset('assets/images/icon.png', height: 80, width: 80),
            alignment: Alignment.center,
            turns: controller,
          ),
          Container(child: Text(helloWord, textAlign: TextAlign.center)),
        ],
      ),
    );
  }
}
