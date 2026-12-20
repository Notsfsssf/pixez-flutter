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

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:pixez/lighting/client_popular_sort.dart';
import 'package:pixez/page/novel/component/novel_lighting_store.dart';

import 'popular_sort_fixtures.dart';

// pages as [id, totalBookmarks, totalView] triples
const p1 = [
  [1, 10, 5],
  [2, 50, 3],
  [3, 30, 9],
];
const p2 = [
  [4, 20, 1],
  [5, 40, 7],
  [6, 15, 2],
];
const p3 = [
  [7, 5, 4],
  [8, 100, 6],
  [9, 7, 8],
];

const bookSort9 = const ClientSortSpec(
  metric: ClientSortMetric.bookmark,
  targetCount: 9,
);
const bookSort6 = const ClientSortSpec(
  metric: ClientSortMetric.bookmark,
  targetCount: 6,
);

(ProviderContainer, NovelLightingStore) openStore(String tag) {
  final container = ProviderContainer();
  addTearDown(container.dispose);
  addTearDown(
    container.listen(novelLightingStoreProvider(tag), (_, __) {}).close,
  );
  final notifier = container.read(novelLightingStoreProvider(tag).notifier);
  return (container, notifier);
}

NovelLightingState stateOf(ProviderContainer container, String tag) =>
    container.read(novelLightingStoreProvider(tag));

Future<void> pumpUntil(bool Function() condition) async {
  for (var i = 0; i < 200 && !condition(); i++) {
    await Future<void>.delayed(Duration.zero);
  }
  expect(condition(), true, reason: 'condition never became true');
}

void main() {
  test(
    'client sort accumulates pages to target then sorts by bookmarks',
    () async {
      final (container, notifier) = openStore('n-accumulate');
      final requests = <String>[];
      await notifier.bind(
        () async => novelPage(p1, next: 'n1'),
        clientSort: bookSort9,
        nextLoader: (url) async {
          requests.add(url);
          return switch (url) {
            'n1' => novelPage(p2, next: 'n2'),
            'n2' => novelPage(p3),
            _ => throw StateError('unexpected url $url'),
          };
        },
      );
      final state = stateOf(container, 'n-accumulate');
      expect(state.scanning, false);
      expect(state.scannedCount, 9);
      expect(state.novels.map((e) => e.totalBookmarks).toList(), [
        100,
        50,
        40,
        30,
        20,
        15,
        10,
        7,
        5,
      ]);
      expect(state.novels.map((e) => e.id).toList(), [
        8,
        2,
        5,
        3,
        4,
        6,
        1,
        9,
        7,
      ]);
      expect(requests, ['n1', 'n2']);
    },
  );

  test('scan stops early when nextUrl exhausts', () async {
    final (container, notifier) = openStore('n-exhaust');
    final requests = <String>[];
    await notifier.bind(
      () async => novelPage(p1, next: 'n1'),
      clientSort: bookSort9, // target 9 but only 6 novels exist
      nextLoader: (url) async {
        requests.add(url);
        return novelPage(p2); // no next_url
      },
    );
    final state = stateOf(container, 'n-exhaust');
    expect(state.scanning, false);
    expect(state.scannedCount, 6);
    expect(state.novels.map((e) => e.id).toList(), [2, 5, 3, 4, 6, 1]);
    expect(requests, ['n1']);
  });

  test('scan dedupes repeated ids across pages', () async {
    final (container, notifier) = openStore('n-dedupe');
    await notifier.bind(
      () async => novelPage(p1, next: 'n1'),
      clientSort: bookSort9,
      nextLoader: (url) async => switch (url) {
        'n1' => novelPage([
          [3, 30, 9],
          [4, 20, 1],
          [5, 40, 7],
        ], next: 'n2'),
        'n2' => novelPage([
          [1, 10, 5],
          [6, 15, 2],
          [7, 5, 4],
        ], next: 'n3'),
        'n3' => novelPage([]),
        _ => throw StateError('unexpected url $url'),
      },
    );
    final state = stateOf(container, 'n-dedupe');
    expect(state.novels.length, 7);
    expect(state.novels.map((e) => e.id).toSet().length, 7);
    expect(state.scannedCount, 7);
    expect(state.scanning, false);
  });

  test('finishScan aborts scan early and sorts what was collected', () async {
    final (container, notifier) = openStore('n-abort');
    final requests = <String>[];
    await notifier.bind(
      () async => novelPage(p1, next: 'n1'),
      clientSort: bookSort9,
      nextLoader: (url) async {
        requests.add(url);
        if (url == 'n2') {
          notifier.finishScan();
          return novelPage(p3);
        }
        return novelPage(p2, next: 'n2');
      },
    );
    final state = stateOf(container, 'n-abort');
    expect(requests, ['n1', 'n2']);
    expect(state.scanning, false);
    expect(state.novels.length, 6);
    expect(state.novels.map((e) => e.id).toList(), [2, 5, 3, 4, 6, 1]);
  });

  test('rebind during scan supersedes old scan', () async {
    final (container, notifier) = openStore('n-supersede');
    final requests = <String>[];
    final gate = Completer<Response>();
    final binding = notifier.bind(
      () async => novelPage(p1, next: 'n1'),
      clientSort: bookSort9,
      nextLoader: (url) async {
        requests.add(url);
        if (url == 'n1') return gate.future;
        return novelPage(p3, next: 'n2');
      },
    );
    await pumpUntil(() => requests.contains('n1'));
    await notifier.bind(
      () async => novelPage([
        [21, 10, 1],
        [22, 20, 2],
      ], next: 'b1'),
      clientSort: bookSort6,
      nextLoader: (url) async {
        requests.add(url);
        return novelPage([
          [23, 30, 3],
        ]);
      },
    );
    gate.complete(novelPage(p2, next: 'n2'));
    await binding;
    final state = stateOf(container, 'n-supersede');
    expect(state.scanning, false);
    expect(state.novels.map((e) => e.id).toList(), [23, 22, 21]);
    expect(state.novels.any((e) => e.id < 20), false);
  });

  test('next while scanning is ignored', () async {
    final (container, notifier) = openStore('n-guard');
    final requests = <String>[];
    final gate = Completer<Response>();
    final binding = notifier.bind(
      () async => novelPage(p1, next: 'n1'),
      clientSort: bookSort9,
      nextLoader: (url) async {
        requests.add(url);
        if (url == 'n1') return gate.future;
        return novelPage(p3);
      },
    );
    await pumpUntil(() => requests.contains('n1'));
    expect(stateOf(container, 'n-guard').scanning, true);
    await notifier.next();
    expect(requests, ['n1']); // the bottom-load was swallowed by the scan
    gate.complete(novelPage(p2, next: 'n2'));
    await binding;
    final state = stateOf(container, 'n-guard');
    expect(requests, ['n1', 'n2']);
    expect(state.novels.length, 9);
    expect(state.scanning, false);
  });

  test('next after scan appends, dedupes and re-sorts', () async {
    final (container, notifier) = openStore('n-append');
    final requests = <String>[];
    Response loader(String url) {
      requests.add(url);
      return switch (url) {
        'n1' => novelPage(p2, next: 'n2'),
        'n2' => novelPage([
          [8, 100, 6],
          [1, 10, 5],
          [9, 7, 8],
        ]),
        _ => throw StateError('unexpected url $url'),
      };
    }

    await notifier.bind(
      () async => novelPage(p1, next: 'n1'),
      clientSort: bookSort6, // scan stops at 6 novels
      nextLoader: (url) async => loader(url),
    );
    expect(stateOf(container, 'n-append').novels.length, 6);
    await notifier.next();
    final state = stateOf(container, 'n-append');
    expect(state.novels.map((e) => e.id).toList(), [8, 2, 5, 3, 4, 6, 1, 9]);
    expect(state.novels.map((e) => e.totalBookmarks).toList(), [
      100,
      50,
      40,
      30,
      20,
      15,
      10,
      7,
    ]);
  });

  test(
    'no clientSort: state stays server order and scanning stays false',
    () async {
      final (container, notifier) = openStore('n-plain');
      await notifier.bind(
        () async => novelPage(p1, next: 'n1'),
        nextLoader: (url) async => novelPage(p2, next: 'n2'),
      );
      var state = stateOf(container, 'n-plain');
      expect(state.scanning, false);
      expect(state.scannedCount, 0);
      expect(state.novels.map((e) => e.id).toList(), [1, 2, 3]);
      await notifier.next();
      state = stateOf(container, 'n-plain');
      // untouched: plain concatenation, unsorted
      expect(state.novels.map((e) => e.id).toList(), [1, 2, 3, 4, 5, 6]);
      expect(state.scanning, false);
    },
  );

  test('a superseded fetch discards its late first page', () async {
    final (container, notifier) = openStore('n-late');
    final gateA = Completer<Response>();
    final gateB = Completer<Response>();
    final requests = <String>[];
    final bindingA = notifier.bind(
      () async => novelPage(p1, next: 'n1'),
      clientSort: bookSort9,
      nextLoader: (url) async {
        requests.add(url);
        return gateA.future;
      },
    );
    await pumpUntil(() => requests.contains('n1'));
    final bindingB = notifier.bind(
      () async => gateB.future,
      clientSort: bookSort6,
      nextLoader: (url) async => novelPage(p3),
    );
    gateA.complete(novelPage(p2, next: 'n2'));
    await bindingA;
    final bindingC = notifier.bind(
      () async => novelPage([
        [31, 10, 1],
        [32, 20, 2],
        [33, 30, 3],
      ]),
      clientSort: bookSort6,
    );
    await bindingC;
    gateB.complete(
      novelPage([
        [41, 1, 1],
        [42, 2, 2],
        [43, 3, 3],
      ]),
    ); // B's stale first page lands after C won
    await bindingB;
    final state = stateOf(container, 'n-late');
    expect(state.novels.map((e) => e.id).toList(), [33, 32, 31]);
    expect(state.scanning, false);
  });
}
