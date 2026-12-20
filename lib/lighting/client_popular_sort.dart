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

const List<int> popularScanTargetPresets = [
  500,
  1000,
  2000,
  4000,
  8000,
  16000,
  32000,
];

/// Maps a possibly stale or hand-edited stored value back onto a preset,
/// defaulting to 1000 when there is nothing to go on.
int normalizeScanTarget(int? value) {
  if (value == null) return 1000;
  for (final preset in popularScanTargetPresets) {
    if (preset == value) return value;
  }
  var best = popularScanTargetPresets.first;
  for (final preset in popularScanTargetPresets) {
    if ((preset - value).abs() < (best - value).abs()) {
      best = preset;
    }
  }
  return best;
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
