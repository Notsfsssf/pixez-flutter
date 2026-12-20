import 'package:dio/dio.dart';

/// Test fixtures for the client popular-sort store tests.
/// Shape mirrors what the pixez models parse: flat `illusts`/`novels` lists
/// with a top-level `next_url` (see models/recommend.dart and the sample
/// payload in models/illust_series_with_id_model.dart).

Map<String, dynamic> illustJson(int id, int bookmarks, int views) => {
  'id': id,
  'title': 't$id',
  'type': 'illust',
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

Map<String, dynamic> novelJson(int id, int bookmarks, int views) => {
  'id': id,
  'title': 'n$id',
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

/// [works] entries are `[id, totalBookmarks, totalView]`.
Response illustPage(List<List<int>> works, {String? next}) => Response(
  requestOptions: RequestOptions(path: 'test://illust'),
  statusCode: 200,
  data: <String, dynamic>{
    'illusts': [for (final w in works) illustJson(w[0], w[1], w[2])],
    'next_url': next,
  },
);

/// [novels] entries are `[id, totalBookmarks, totalView]`.
Response novelPage(List<List<int>> novels, {String? next}) => Response(
  requestOptions: RequestOptions(path: 'test://novel'),
  statusCode: 200,
  data: <String, dynamic>{
    'novels': [for (final n in novels) novelJson(n[0], n[1], n[2])],
    'next_url': next,
  },
);
