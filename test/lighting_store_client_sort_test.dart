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
import 'package:pixez/lighting/lighting_store.dart';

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

(ProviderContainer, LightingStore) openStore(String tag) {
  final container = ProviderContainer();
  addTearDown(container.dispose);
  final sub = container.listen(lightingStoreProvider(tag), (_, __) {});
  addTearDown(sub.close);
  final notifier = container.read(lightingStoreProvider(tag).notifier);
  return (container, notifier);
}

LightingState stateOf(ProviderContainer container, String tag) =>
    container.read(lightingStoreProvider(tag));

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
      final (container, notifier) = openStore('t-accumulate');
      final requests = <String>[];
      await notifier.bind(
        ApiForceSource(
          futureGet: (force) async => illustPage(p1, next: 'n1'),
          clientSort: bookSort9,
          nextLoader: (url) async {
            requests.add(url);
            return switch (url) {
              'n1' => illustPage(p2, next: 'n2'),
              'n2' => illustPage(p3),
              _ => throw StateError('unexpected url $url'),
            };
          },
        ),
      );
      final state = stateOf(container, 't-accumulate');
      expect(state.scanning, false);
      expect(state.scannedCount, 9);
      expect(state.iStores.map((e) => e.totalBookmarks).toList(), [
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
      expect(state.iStores.map((e) => e.id).toList(), [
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
    final (container, notifier) = openStore('t-exhaust');
    final requests = <String>[];
    await notifier.bind(
      ApiForceSource(
        futureGet: (force) async => illustPage(p1, next: 'n1'),
        clientSort: bookSort9, // target 9 but only 6 works exist
        nextLoader: (url) async {
          requests.add(url);
          return illustPage(p2); // no next_url
        },
      ),
    );
    final state = stateOf(container, 't-exhaust');
    expect(state.scanning, false);
    expect(state.scannedCount, 6);
    expect(state.iStores.map((e) => e.id).toList(), [2, 5, 3, 4, 6, 1]);
    expect(requests, ['n1']);
  });

  test('scan dedupes repeated ids across pages', () async {
    final (container, notifier) = openStore('t-dedupe');
    await notifier.bind(
      ApiForceSource(
        futureGet: (force) async => illustPage(p1, next: 'n1'),
        clientSort: bookSort9,
        nextLoader: (url) async => switch (url) {
          // repeats id 3, adds 4 and 5
          'n1' => illustPage([
            [3, 30, 9],
            [4, 20, 1],
            [5, 40, 7],
          ], next: 'n2'),
          // repeats id 1, adds 6 and 7
          'n2' => illustPage([
            [1, 10, 5],
            [6, 15, 2],
            [7, 5, 4],
          ], next: 'n3'),
          'n3' => illustPage([]),
          _ => throw StateError('unexpected url $url'),
        },
      ),
    );
    final state = stateOf(container, 't-dedupe');
    expect(state.iStores.length, 7);
    expect(state.iStores.map((e) => e.id).toSet().length, 7);
    expect(state.scannedCount, 7);
    expect(state.scanning, false);
  });

  test('finishScan aborts scan early and sorts what was collected', () async {
    final (container, notifier) = openStore('t-abort');
    final requests = <String>[];
    await notifier.bind(
      ApiForceSource(
        futureGet: (force) async => illustPage(p1, next: 'n1'),
        clientSort: bookSort9,
        nextLoader: (url) async {
          requests.add(url);
          if (url == 'n2') {
            // "Show now" pressed while page 3 is in flight: its data is
            // discarded, the scan ranks the six works already collected.
            notifier.finishScan();
            return illustPage(p3);
          }
          return illustPage(p2, next: 'n2');
        },
      ),
    );
    final state = stateOf(container, 't-abort');
    expect(requests, ['n1', 'n2']);
    expect(state.scanning, false);
    expect(state.iStores.length, 6);
    expect(state.iStores.map((e) => e.id).toList(), [2, 5, 3, 4, 6, 1]);
  });

  test('source update during scan supersedes old scan', () async {
    final (container, notifier) = openStore('t-supersede');
    final requests = <String>[];
    final gate = Completer<Response>();
    final binding = notifier.bind(
      ApiForceSource(
        futureGet: (force) async => illustPage(p1, next: 'n1'),
        clientSort: bookSort9,
        nextLoader: (url) async {
          requests.add(url);
          if (url == 'n1') return gate.future;
          return illustPage(p3, next: 'n2');
        },
      ),
    );
    await pumpUntil(() => requests.contains('n1'));
    // User re-picks the sort while page 2 of the old scan is in flight.
    await notifier.update(
      ApiForceSource(
        futureGet: (force) async => illustPage([
          [21, 10, 1],
          [22, 20, 2],
        ], next: 'b1'),
        clientSort: bookSort6,
        nextLoader: (url) async {
          requests.add(url);
          return illustPage([
            [23, 30, 3],
          ]);
        },
      ),
    );
    gate.complete(illustPage(p2, next: 'n2'));
    await binding;
    final state = stateOf(container, 't-supersede');
    expect(state.scanning, false);
    // Only the new scan's works are present; the old scan's late page 2 was
    // discarded instead of polluting the new result.
    expect(state.iStores.map((e) => e.id).toList(), [23, 22, 21]);
    expect(state.iStores.any((e) => e.id < 20), false);
  });

  test('fetchNext while scanning is ignored', () async {
    final (container, notifier) = openStore('t-guard');
    final requests = <String>[];
    final gate = Completer<Response>();
    final binding = notifier.bind(
      ApiForceSource(
        futureGet: (force) async => illustPage(p1, next: 'n1'),
        clientSort: bookSort9,
        nextLoader: (url) async {
          requests.add(url);
          if (url == 'n1') return gate.future;
          return illustPage(p3);
        },
      ),
    );
    await pumpUntil(() => requests.contains('n1'));
    expect(stateOf(container, 't-guard').scanning, true);
    expect(await notifier.fetchNext(), false);
    gate.complete(illustPage(p2, next: 'n2'));
    await binding;
    final state = stateOf(container, 't-guard');
    expect(requests, ['n1', 'n2']);
    expect(state.iStores.length, 9);
    expect(state.scanning, false);
  });

  test('fetchNext after scan appends, dedupes and re-sorts', () async {
    final (container, notifier) = openStore('t-append');
    final requests = <String>[];
    Response loader(String url) {
      requests.add(url);
      return switch (url) {
        'n1' => illustPage(p2, next: 'n2'),
        'n2' => illustPage([
          [8, 100, 6],
          [1, 10, 5],
          [9, 7, 8],
        ]),
        _ => throw StateError('unexpected url $url'),
      };
    }

    await notifier.bind(
      ApiForceSource(
        futureGet: (force) async => illustPage(p1, next: 'n1'),
        clientSort: bookSort6, // scan stops at 6 works
        nextLoader: (url) async => loader(url),
      ),
    );
    expect(stateOf(container, 't-append').iStores.length, 6);
    expect(await notifier.fetchNext(), true);
    final state = stateOf(container, 't-append');
    expect(state.iStores.map((e) => e.id).toList(), [8, 2, 5, 3, 4, 6, 1, 9]);
    expect(state.iStores.map((e) => e.totalBookmarks).toList(), [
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
      final (container, notifier) = openStore('t-plain');
      await notifier.bind(
        ApiForceSource(
          futureGet: (force) async => illustPage(p1, next: 'n1'),
          nextLoader: (url) async => illustPage(p2, next: 'n2'),
        ),
      );
      var state = stateOf(container, 't-plain');
      expect(state.scanning, false);
      expect(state.scannedCount, 0);
      expect(state.iStores.map((e) => e.id).toList(), [1, 2, 3]);
      expect(await notifier.fetchNext(), true);
      state = stateOf(container, 't-plain');
      // untouched: plain concatenation, unsorted, duplicates kept
      expect(state.iStores.map((e) => e.id).toList(), [1, 2, 3, 4, 5, 6]);
      expect(state.scanning, false);
    },
  );

  test('a superseded fetch discards its late first page', () async {
    final (container, notifier) = openStore('t-late');
    final gateA = Completer<Response>();
    final gateB = Completer<Response>();
    final requests = <String>[];
    final bindingA = notifier.bind(
      ApiForceSource(
        futureGet: (force) async => illustPage(p1, next: 'n1'),
        clientSort: bookSort9,
        nextLoader: (url) async {
          requests.add(url);
          return gateA.future;
        },
      ),
    );
    await pumpUntil(
      () => requests.contains('n1'),
    ); // scan parked, lock released
    final bindingB = notifier.update(
      ApiForceSource(
        futureGet: (force) async => gateB.future,
        clientSort: bookSort6,
        nextLoader: (url) async => illustPage(p3),
      ),
    );
    gateA.complete(illustPage(p2, next: 'n2')); // A wakes, sees new gen, quits
    await bindingA;
    final bindingC = notifier.update(
      ApiForceSource(
        futureGet: (force) async => illustPage([
          [31, 10, 1],
          [32, 20, 2],
          [33, 30, 3],
        ]),
        clientSort: bookSort6,
      ),
    );
    await bindingC;
    gateB.complete(
      illustPage([
        [41, 1, 1],
        [42, 2, 2],
        [43, 3, 3],
      ]),
    ); // B's stale first page lands after C won
    await bindingB;
    final state = stateOf(container, 't-late');
    expect(state.iStores.map((e) => e.id).toList(), [33, 32, 31]);
    expect(state.scanning, false);
  });
}
