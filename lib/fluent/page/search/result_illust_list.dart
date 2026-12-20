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

import 'dart:async';

import 'package:fluent_ui/fluent_ui.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart' show DateTimeRange;
import 'package:pixez/i18n.dart';
import 'package:pixez/fluent/lighting/fluent_lighting_page.dart';
import 'package:pixez/lighting/client_popular_sort.dart';
import 'package:pixez/lighting/lighting_store.dart';
import 'package:pixez/network/api_client.dart';
import 'package:pixez/store/account_store.dart';
import 'package:pixez/store/top_store.dart';
import 'package:pixez/store/user_setting.dart';

class ResultIllustList extends ConsumerStatefulWidget {
  final String word;

  const ResultIllustList({Key? key, required this.word}) : super(key: key);

  @override
  _ResultIllustListState createState() => _ResultIllustListState();
}

class _ResultIllustListState extends ConsumerState<ResultIllustList> {
  late ApiForceSource futureGet;
  late ScrollController _scrollController;
  late StreamSubscription<String> listen;

  @override
  void initState() {
    _scrollController = ScrollController();
    futureGet = ApiForceSource(
      futureGet: (e) => apiClient.getSearchIllust(widget.word),
    );
    super.initState();
    listen = ref.read(topStoreProvider).topStream.listen((event) {
      if (event == "401") {
        _scrollController.position.jumpTo(0);
      }
    });
  }

  @override
  void dispose() {
    listen.cancel();
    super.dispose();
  }

  List<int> starNum = [
    0,
    100,
    250,
    500,
    1000,
    5000,
    7500,
    10000,
    20000,
    30000,
    50000,
    100000,
  ];

  final sort = [
    "date_desc",
    "date_asc",
    "popular_desc",
    "popular_male_desc",
    "popular_female_desc",
    clientViewSortKey,
  ];
  static List<String> search_target = [
    "partial_match_for_tags",
    "exact_match_for_tags",
    "title_and_caption",
  ];
  String searchTarget = search_target[0];
  String selectSort = "date_desc";
  int selectStarNum = 0;
  // double starValue = 0.0;

  @override
  Widget build(BuildContext context) {
    return ScaffoldPage(
      header: Align(
        alignment: Alignment.centerRight,
        child: Row(
          children: [
            IconButton(
              icon: Icon(FluentIcons.date_time),
              onPressed: () {
                _buildShowDateRange(context);
              },
            ),
            _buildStar(),
            IconButton(
              icon: Icon(FluentIcons.filter),
              onPressed: () {
                _buildShowBottomSheet(context);
                // _showMaterialBottom();
              },
            ),
          ],
        ),
      ),
      content: LightingList(
        source: futureGet,
        scrollController: _scrollController,
      ),
    );
  }

  DateTimeRange? _dateTimeRange;

  Future _buildShowDateRange(BuildContext context) async {
    throw Exception('Not Impliment');
    // DateTimeRange? dateTimeRange = await showDateRangePicker(
    //     context: context,
    //     initialDateRange: _dateTimeRange,
    //     firstDate: DateTime.fromMillisecondsSinceEpoch(
    //         DateTime.now().millisecondsSinceEpoch -
    //             (24 * 60 * 60 * 365 * 1000 * 8)),
    //     lastDate: DateTime.now());
    // if (dateTimeRange != null) {
    //   _dateTimeRange = dateTimeRange;
    //   setState(() {
    //     _changeQueryParams();
    //   });
    // }
  }

  _changeQueryParams() {
    // Client-side popular/view ranking: the API call stays in date order and
    // the store scans + ranks a window of results (no premium required).
    final clientSort = clientSortSpecFor(
      selectSort,
      ref.read(userSettingProvider).popularScanTargetCount,
    );
    if (_starValue == 0)
      futureGet = ApiForceSource(
        futureGet: (bool e) => apiClient.getSearchIllust(
          widget.word,
          search_target: searchTarget,
          sort: apiSortParam(selectSort),
          start_date: _dateTimeRange?.start,
          end_date: _dateTimeRange?.end,
          bookmark_num: null,
        ),
        clientSort: clientSort,
      );
    else
      futureGet = ApiForceSource(
        futureGet: (bool e) => apiClient.getSearchIllust(
          '${widget.word} ${_starValue}users入り',
          search_target: searchTarget,
          sort: apiSortParam(selectSort),
          start_date: _dateTimeRange?.start,
          end_date: _dateTimeRange?.end,
          bookmark_num: null,
        ),
        clientSort: clientSort,
      );
  }

  void _buildShowBottomSheet(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) => ContentDialog(
        title: Text(I18n.of(context).filter),
        content: StatefulBuilder(
          builder: (_, setS) {
            return SafeArea(
              child: LayoutBuilder(
                builder: (context, constraints) => Container(
                  width: constraints.maxWidth,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: <Widget>[
                      Padding(
                        padding: const EdgeInsets.all(8.0),
                        child: SizedBox(
                          width: double.infinity,
                          child: ComboBox<int>(
                            value: search_target.indexOf(searchTarget),
                            items: [
                              ComboBoxItem(
                                child: Text(
                                  I18n.of(context).partial_match_for_tag,
                                ),
                                value: 0,
                              ),
                              ComboBoxItem(
                                child: Text(
                                  I18n.of(context).exact_match_for_tag,
                                ),
                                value: 1,
                              ),
                              ComboBoxItem(
                                child: Text(I18n.of(context).title_and_caption),
                                value: 2,
                              ),
                            ],
                            onChanged: (int? index) {
                              setS(() {
                                searchTarget = search_target[index!];
                              });
                            },
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.all(8.0),
                        child: SizedBox(
                          width: double.infinity,
                          child: ComboBox<int>(
                            value: selectSort == clientBookmarkSortKey
                                ? 2
                                : sort.indexOf(selectSort),
                            items: [
                              ComboBoxItem(
                                child: Text(I18n.of(context).date_desc),
                                value: 0,
                              ),
                              ComboBoxItem(
                                child: Text(I18n.of(context).date_asc),
                                value: 1,
                              ),
                              ComboBoxItem(
                                child: Text(I18n.of(context).popular_desc),
                                value: 2,
                              ),
                              ComboBoxItem(
                                child: Text(I18n.of(context).popular_male_desc),
                                value: 3,
                              ),
                              ComboBoxItem(
                                child: Text(
                                  I18n.of(context).popular_female_desc,
                                ),
                                value: 4,
                              ),
                              ComboBoxItem(
                                child: Text(I18n.of(context).view_desc),
                                value: 5,
                              ),
                            ],
                            onChanged: (int? index) {
                              final account = ref
                                  .read(accountStoreProvider)
                                  .now;
                              if (index == 2 &&
                                  account != null &&
                                  account.isPremium == 0) {
                                // Free account: client-side bookmark ranking
                                // instead of a premium nag.
                                setS(() {
                                  selectSort = clientBookmarkSortKey;
                                });
                                return;
                              }
                              setS(() {
                                selectSort = sort[index!];
                              });
                            },
                          ),
                        ),
                      ),
                      Container(height: 16),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
        actions: [
          FilledButton(
            onPressed: () {
              setState(() {
                _changeQueryParams();
              });
              Navigator.of(context).pop();
            },
            child: Text(I18n.of(context).apply),
          ),
          Button(
            onPressed: () {
              Navigator.of(context).pop();
            },
            child: Text(I18n.of(context).cancel),
          ),
        ],
      ),
    );
  }

  int _starValue = 0;

  Widget _buildStar() {
    return ComboBox(
      value: _starValue,
      icon: Icon(FluentIcons.sort),
      items: starNum.map((int value) {
        if (value > 0) {
          return ComboBoxItem(
            value: value,
            child: Text("${value} users入り"),
            onTap: () {
              setState(() {
                _starValue = value;
                _changeQueryParams();
              });
            },
          );
        } else {
          return ComboBoxItem(
            value: value,
            child: Text("Default"),
            onTap: () {
              setState(() {
                _starValue = value;
                _changeQueryParams();
              });
            },
          );
        }
      }).toList(),
    );
  }
}
