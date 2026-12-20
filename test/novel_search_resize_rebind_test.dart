/*
 * Copyright (C) 2026. by perol_notsf, All rights reserved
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
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pixez/models/account.dart';
import 'package:pixez/network/pixiv_cache_manager.dart';
import 'package:pixez/page/novel/search/novel_result_list.dart';
import 'package:pixez/src/generated/i18n/app_localizations.dart';
import 'package:pixez/store/account_store.dart';
import 'package:pixez/store/mute_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pixez/network/api_client.dart';

import 'popular_sort_fixtures.dart';

/// Serves the stubbed pixiv responses the novel search page asks for and
/// records every request URI, so the test can count rescans.
class _FakeAdapter implements HttpClientAdapter {
  _FakeAdapter(this.stubs);

  final List<_Stub> stubs;
  final List<String> seen = [];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<List<int>>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final url = options.uri.toString();
    seen.add(url);
    final stub = stubs.firstWhere(
      (s) => url.contains(s.match),
      orElse: () => throw StateError('unexpected request $url'),
    );
    await stub.gate?.future;
    return ResponseBody.fromString(
      jsonEncode(stub.body()),
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

class _Stub {
  _Stub(this.match, this.body, {this.gate});

  final String match;
  final Map<String, dynamic> Function() body;
  final Completer<void>? gate;
}

class _FreeAccountStore extends AccountStore {
  @override
  AccountState build() {
    return AccountState(
      now: AccountPersist(
        userId: '7',
        userImage: 'u',
        accessToken: 'a',
        refreshToken: 'r',
        deviceToken: 'd',
        passWord: 'p',
        name: 'free',
        account: 'free',
        mailAddress: 'm@x',
        isPremium: 0,
        xRestrict: 0,
        isMailAuthorized: 0,
      ),
    );
  }
}

class _Harness extends StatefulWidget {
  const _Harness({super.key, required this.childBuilder});

  /// Invoked on every rebuild, exactly as an ancestor route/page would rebuild
  /// its subtree when the window metrics change.
  final Widget Function() childBuilder;

  @override
  State<_Harness> createState() => _HarnessState();
}

class _HarnessState extends State<_Harness> {
  int tick = 0;

  /// A parent rebuild with unchanged logical content: what a window-manager
  /// resize (small window <-> fullscreen) delivers down the tree.
  void resize() => setState(() => tick++);

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text('tick $tick'),
        Expanded(child: widget.childBuilder()),
      ],
    );
  }
}

final labels = lookupAppLocalizations(const Locale('en', 'US'));

Future<void> settle(
  WidgetTester tester,
  bool Function() done, {
  int maxPumps = 120,
  String Function()? debugDump,
}) async {
  for (var i = 0; i < maxPumps; i++) {
    await tester.pump(const Duration(milliseconds: 50));
    if (done()) return;
  }
  fail(
    'condition never became true within $maxPumps pumps; '
    '${debugDump?.call() ?? ''}',
  );
}

/// Pump [frames] frames unconditionally: lets sheet/route animations finish
/// (the image spinner below animates forever, so pumpAndSettle is unusable).
Future<void> drain(WidgetTester tester, int frames) async {
  for (var i = 0; i < frames; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

int _count(List<String> seen, String match) =>
    seen.where((u) => u.contains(match)).length;

void main() {
  setUpAll(() {
    for (final channel in [
      'plugins.flutter.io/path_provider',
      'plugins.flutter.io/path_provider_foundation',
    ]) {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
            MethodChannel(channel),
            (call) async => '/tmp/pixez_test_cache',
          );
    }
    PixivCacheManager.initialize(Dio());
  });

  testWidgets(
    'resizing the window does not restart a novel popular scan from zero',
    (tester) async {
      final Dio original = apiClient.httpClient;
      final gateScan = Completer<void>();
      final adapter = _FakeAdapter([
        // apiClient.getNext() mangles the path (relative-URL trick), so match
        // the scan page by its lower-cased remainder.
        _Stub('scan-a1', () {
          return <String, dynamic>{
            'novels': [novelJson(12, 100, 9)],
            'next_url': null,
          };
        }, gate: gateScan),
        _Stub('search/novel', () {
          return <String, dynamic>{
            'novels': [novelJson(11, 40, 7)],
            'next_url': 'https://app-api.pixiv.net/scan-a1',
          };
        }),
      ]);
      final harnessKey = GlobalKey<_HarnessState>();
      await tester.binding.setSurfaceSize(const Size(1000, 1600));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      try {
        apiClient.httpClient = Dio(
          BaseOptions(baseUrl: 'https://app-api.pixiv.net'),
        )..httpClientAdapter = adapter;
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              accountStoreProvider.overrideWith(() => _FreeAccountStore()),
              muteStoreProvider.overrideWith(() => _EmptyMuteStore()),
            ],
            child: MaterialApp(
              locale: const Locale('en', 'US'),
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              home: Scaffold(
                body: _Harness(
                  key: harnessKey,
                  childBuilder: () => NovelResultList(word: 'testword'),
                ),
              ),
            ),
          ),
        );
        await settle(
          tester,
          () => _count(adapter.seen, 'search/novel') == 1,
          debugDump: () => 'seen=${adapter.seen}',
        );
        // Let the initial load land in the list before the sheet opens: the
        // apply-time riverpod debug assert needs the previous fetch finished.
        await settle(
          tester,
          () => find.text('n11').evaluate().isNotEmpty,
          debugDump: () => 'seen=${adapter.seen}',
        );

        // Free account picks "Popular" in the filter sheet, then applies.
        await tester.tap(find.byIcon(Icons.filter_alt_outlined).first);
        await drain(tester, 10);
        expect(find.text(labels.popular_desc), findsOneWidget);
        await tester.tap(find.text(labels.popular_desc).last);
        await tester.pump(const Duration(milliseconds: 100));
        await tester.tap(find.text(labels.apply).last);
        await settle(
          tester,
          () =>
              find.text(labels.scanning_popular(1, 1000)).evaluate().isNotEmpty,
          debugDump: () => 'seen=${adapter.seen}',
        );
        // init load + EasyRefresh refreshOnStart + applied query = 3
        expect(_count(adapter.seen, 'search/novel'), 3);
        expect(_count(adapter.seen, 'scan-a1'), 1);

        // The user drags the app into a small window mid-scan.
        harnessKey.currentState!.resize();
        await drain(tester, 8);
        expect(
          _count(adapter.seen, 'search/novel'),
          3,
          reason: 'resize must not rebind the list and rescan from page 1',
        );
        expect(
          _count(adapter.seen, 'scan-a1'),
          1,
          reason: 'the in-flight scan page must still be the only scan request',
        );
        expect(find.text(labels.scanning_popular(1, 1000)), findsOneWidget);

        gateScan.complete();
        await settle(
          tester,
          () => find.text('n12').evaluate().isNotEmpty,
          debugDump: () => 'seen=${adapter.seen}',
        );
        expect(find.text(labels.scanning_popular(1, 1000)), findsNothing);
        // Ranked: novel 12 (100 bookmarks) above novel 11 (40 bookmarks).
        final b12 = tester.getRect(find.text('n12'));
        final b11 = tester.getRect(find.text('n11'));
        expect(b12.top < b11.top, true);
      } finally {
        apiClient.httpClient = original;
      }
    },
  );
}

class _EmptyMuteStore extends MuteStore {
  @override
  MuteState build() => const MuteState();
}
