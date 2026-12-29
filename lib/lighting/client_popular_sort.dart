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

// Client-side "sort by popularity" helpers, the pixez counterpart of the
// Pixiv Sort userscript (https://greasyfork.org/zh-CN/scripts/600266-pixiv-sort):
// pixiv's server ignores popular order for free accounts, so we list works in
// date order and rank them locally by the real bookmark/view counts every list
// response already carries (total_bookmarks / total_view).
//
// This is a window approximation: only the scanned prefix participates in the
// ranking, so an old work that blew up before the window can never enter it,
// and pixiv's own popular order additionally weighs hidden/deleted works.
// Works that tie rank by id, so the order stays deterministic across page
// appends.

import 'dart:math' as math;

import 'package:dio/dio.dart';
import 'package:pixez/models/illust.dart';
import 'package:pixez/models/novel_recom_response.dart';

enum ClientSortMetric { bookmark, view }

class ClientSortSpec {
  final ClientSortMetric metric;
  final int targetCount;

  const ClientSortSpec({required this.metric, required this.targetCount});

  // Value equality: lists rebind when the sort actually changed, not when the
  // parent rebuilt with an equal spec.
  @override
  bool operator ==(Object other) =>
      other is ClientSortSpec &&
      other.metric == metric &&
      other.targetCount == targetCount;

  @override
  int get hashCode => Object.hash(metric, targetCount);
}

/// Pseudo sort keys: they are persisted and selected in the UI, but never sent
/// to the API (see [apiSortParam]) — the request runs in date order and the
/// store ranks the accumulated pages locally.
const String clientBookmarkSortKey = 'client_bookmark_desc';
const String clientViewSortKey = 'client_view_desc';

bool isClientSortKey(String sort) =>
    sort == clientBookmarkSortKey || sort == clientViewSortKey;

/// The sort parameter to actually send to the API for a selected sort key.
String apiSortParam(String sort) => isClientSortKey(sort) ? 'date_desc' : sort;

ClientSortSpec? clientSortSpecFor(String sort, int targetCount) {
  if (sort == clientBookmarkSortKey) {
    return ClientSortSpec(
      metric: ClientSortMetric.bookmark,
      targetCount: targetCount,
    );
  }
  if (sort == clientViewSortKey) {
    return ClientSortSpec(
      metric: ClientSortMetric.view,
      targetCount: targetCount,
    );
  }
  return null;
}

/// [popularScanUnlimited] keeps paging until the API runs out of works.
const List<int> popularScanTargetPresets = [
  300,
  600,
  1200,
  4800,
  9600,
  48000,
  popularScanUnlimited,
];

/// Sentinel target: scan until the list is exhausted or "show now".
const int popularScanUnlimited = -1;

/// Maps a possibly stale or hand-edited stored value back onto a preset,
/// defaulting to 1200 when there is nothing to go on.
int normalizeScanTarget(int? value) {
  if (value == null) return 1200;
  for (final preset in popularScanTargetPresets) {
    if (preset == value) return value;
  }
  var best = popularScanTargetPresets.first;
  for (final preset in popularScanTargetPresets) {
    if (preset < 0) continue; // unlimited only matches itself
    if ((preset - value).abs() < (best - value).abs()) {
      best = preset;
    }
  }
  return best;
}

/// Minimum gap between scan-page requests: pixiv rate-limits bursty search
/// pagination (the Pixiv Sort userscript paces searches at 500ms for the same
/// reason); the scan loop is the only machine-paced caller in the app.
const Duration scanPageGap = Duration(milliseconds: 500);

/// Fetches one scan page, pacing requests and recovering from pixiv's
/// 403/429 throttling: honors Retry-After when parseable, otherwise doubles
/// a jittered backoff up to [retryCap], for at most 3 retries. Returns null
/// when the page is unrecoverable or [aborted] fired during a wait — the
/// caller then ranks what it has (window truncated). Non-throttle errors
/// give up immediately.
Future<Response?> scanNextPage(
  Future<Response> Function(String url) loader,
  String url, {
  required bool Function() aborted,
  Duration gap = scanPageGap,
  int maxRetries = 3,
  Duration retryCap = const Duration(seconds: 120),
}) async {
  await _sleepChecked(gap, aborted);
  if (aborted()) return null;
  var backoff = const Duration(seconds: 2);
  for (var attempt = 0;; attempt++) {
    try {
      return await loader(url);
    } on DioException catch (e) {
      final status = e.response?.statusCode;
      final throttled = status == 403 || status == 429;
      if (!throttled || attempt >= maxRetries || aborted()) {
        print(e);
        return null;
      }
      // http-date Retry-After is not parseable here; exponential backoff
      // covers it.
      final secs = int.tryParse(e.response?.headers.value('retry-after') ?? '');
      var wait = secs != null ? Duration(seconds: secs) : backoff;
      wait += Duration(milliseconds: math.Random().nextInt(500));
      backoff = backoff * 2 < retryCap ? backoff * 2 : retryCap;
      if (wait > retryCap) wait = retryCap;
      await _sleepChecked(wait, aborted);
      if (aborted()) return null;
    }
  }
}

Future<void> _sleepChecked(Duration total, bool Function() aborted) async {
  var left = total.inMilliseconds;
  while (left > 0 && !aborted()) {
    final step = left < 100 ? left : 100;
    await Future<void>.delayed(Duration(milliseconds: step));
    left -= step;
  }
}

int _illustScore(Illusts e, ClientSortMetric metric) =>
    metric == ClientSortMetric.bookmark ? e.totalBookmarks : e.totalView;

int _novelScore(Novel e, ClientSortMetric metric) =>
    metric == ClientSortMetric.bookmark ? e.totalBookmarks : e.totalView;

/// Descending by [metric]'s count, ties by id descending.
List<Illusts> sortIllustsClient(List<Illusts> items, ClientSortMetric metric) {
  final sorted = List<Illusts>.from(items);
  sorted.sort((a, b) {
    final byScore = _illustScore(b, metric).compareTo(_illustScore(a, metric));
    return byScore != 0 ? byScore : b.id.compareTo(a.id);
  });
  return sorted;
}

/// Descending by [metric]'s count, ties by id descending.
List<Novel> sortNovelsClient(List<Novel> items, ClientSortMetric metric) {
  final sorted = List<Novel>.from(items);
  sorted.sort((a, b) {
    final byScore = _novelScore(b, metric).compareTo(_novelScore(a, metric));
    return byScore != 0 ? byScore : b.id.compareTo(a.id);
  });
  return sorted;
}
