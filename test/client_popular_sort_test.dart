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
import 'package:flutter_test/flutter_test.dart';
import 'package:pixez/lighting/client_popular_sort.dart';
import 'package:pixez/models/illust.dart';
import 'package:pixez/models/novel_recom_response.dart';

Map<String, dynamic> _illustJson(
  int id,
  int bookmarks,
  int views, {
  String type = 'illust',
}) => {
  'id': id,
  'title': 't$id',
  'type': type,
  'image_urls': <String, dynamic>{
    'square_medium': 'u',
    'medium': 'u',
    'large': 'u',
  },
  'caption': '',
  'restrict': 0,
  'user': <String, dynamic>{
    'id': 1,
    'name': 'n',
    'account': 'a',
    'profile_image_urls': <String, dynamic>{'medium': 'p'},
    'is_followed': false,
  },
  'tags': [],
  'tools': [],
  'create_date': '2024-01-01T00:00:00+09:00',
  'page_count': 1,
  'width': 100,
  'height': 100,
  'sanity_level': 2,
  'x_restrict': 0,
  'meta_pages': [],
  'total_view': views,
  'total_bookmarks': bookmarks,
  'is_bookmarked': false,
  'visible': true,
  'is_muted': false,
  'illust_ai_type': 1,
  'total_comments': 0,
};

Map<String, dynamic> _novelJson(int id, int bookmarks, int views) => {
  'id': id,
  'title': 't$id',
  'caption': '',
  'restrict': 0,
  'x_restrict': 0,
  'is_original': false,
  'image_urls': <String, dynamic>{
    'square_medium': 'u',
    'medium': 'u',
    'large': 'u',
  },
  'create_date': '2024-01-01T00:00:00+09:00',
  'tags': [],
  'page_count': 1,
  'text_length': 100,
  'user': <String, dynamic>{
    'id': 1,
    'name': 'n',
    'account': 'a',
    'profile_image_urls': <String, dynamic>{'medium': 'p'},
    'is_followed': false,
  },
  'series': <String, dynamic>{},
  'is_bookmarked': false,
  'total_bookmarks': bookmarks,
  'total_view': views,
  'visible': true,
  'total_comments': 0,
  'is_muted': false,
  'is_mypixiv_only': false,
  'is_x_restricted': false,
  'novel_ai_type': 0,
};

List<Illusts> _illusts(List<List<int>> specs) =>
    specs.map((s) => Illusts.fromJson(_illustJson(s[0], s[1], s[2]))).toList();

List<Novel> _novels(List<List<int>> specs) =>
    specs.map((s) => Novel.fromJson(_novelJson(s[0], s[1], s[2]))).toList();

void main() {
  test(
    'apiSortParam maps pseudo keys to date_desc and passes others through',
    () {
      expect(apiSortParam(clientBookmarkSortKey), 'date_desc');
      expect(apiSortParam(clientViewSortKey), 'date_desc');
      expect(apiSortParam('popular_desc'), 'popular_desc');
      expect(apiSortParam('date_asc'), 'date_asc');
      expect(isClientSortKey(clientBookmarkSortKey), true);
      expect(isClientSortKey(clientViewSortKey), true);
      expect(isClientSortKey('popular_desc'), false);
    },
  );

  test('clientSortSpecFor returns spec only for pseudo keys', () {
    expect(
      clientSortSpecFor(clientBookmarkSortKey, 600)?.metric,
      ClientSortMetric.bookmark,
    );
    expect(
      clientSortSpecFor(clientViewSortKey, 600)?.metric,
      ClientSortMetric.view,
    );
    expect(clientSortSpecFor(clientBookmarkSortKey, 600)?.targetCount, 600);
    expect(clientSortSpecFor('date_desc', 600), isNull);
    expect(clientSortSpecFor('popular_desc', 600), isNull);
  });

  test(
    'ClientSortSpec has value equality so widgets can detect unchanged specs',
    () {
      expect(
        clientSortSpecFor(clientBookmarkSortKey, 600),
        const ClientSortSpec(
          metric: ClientSortMetric.bookmark,
          targetCount: 600,
        ),
      );
      expect(
        ClientSortSpec(metric: ClientSortMetric.view, targetCount: 100) ==
            ClientSortSpec(metric: ClientSortMetric.view, targetCount: 200),
        false,
      );
    },
  );

  test('sortIllustsClient sorts by bookmarks desc, tie-break by id desc', () {
    final sorted = sortIllustsClient(
      _illusts([
        [101, 30, 9999],
        [102, 50, 10],
        [103, 30, 1],
      ]),
      ClientSortMetric.bookmark,
    );
    expect(sorted.map((e) => e.id), [102, 103, 101]);
  });

  test('sortIllustsClient sorts by views when metric is view', () {
    final sorted = sortIllustsClient(
      _illusts([
        [201, 100, 50],
        [202, 10, 500],
        [203, 1, 500],
      ]),
      ClientSortMetric.view,
    );
    expect(sorted.map((e) => e.id), [203, 202, 201]);
  });

  test('sortNovelsClient mirrors illust behavior for bookmarks and views', () {
    expect(
      sortNovelsClient(
        _novels([
          [301, 30, 9999],
          [302, 50, 10],
          [303, 30, 1],
        ]),
        ClientSortMetric.bookmark,
      ).map((e) => e.id),
      [302, 303, 301],
    );
    expect(
      sortNovelsClient(
        _novels([
          [311, 100, 50],
          [312, 10, 500],
          [313, 1, 500],
        ]),
        ClientSortMetric.view,
      ).map((e) => e.id),
      [313, 312, 311],
    );
  });

  test('normalizeScanTarget picks nearest preset for dirty stored values', () {
    expect(normalizeScanTarget(500), 500);
    expect(normalizeScanTarget(32000), 32000);
    expect(normalizeScanTarget(null), 1000);
    expect(normalizeScanTarget(600), 500);
    expect(normalizeScanTarget(777), 1000);
    expect(normalizeScanTarget(50), 500);
    expect(normalizeScanTarget(2500), 2000);
    expect(normalizeScanTarget(999999), 32000);
  });
}
