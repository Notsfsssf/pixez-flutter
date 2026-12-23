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

import 'package:bot_toast/bot_toast.dart';
import 'package:fluent_ui/fluent_ui.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart' show DateTimeRange;
import 'package:pixez/er/prefer.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/fluent/lighting/fluent_lighting_page.dart';
import 'package:pixez/lighting/lighting_store.dart';
import 'package:pixez/network/api_client.dart';
import 'package:pixez/store/account_store.dart';
import 'package:pixez/store/top_store.dart';

enum SearchDatePreset { none, day1, week1, month1, month6, year1, custom }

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
    checkInit();
    super.initState();
    listen = ref.read(topStoreProvider).topStream.listen((event) {
      if (event == "401") {
        _scrollController.position.jumpTo(0);
      }
    });
  }

  Future<void> checkInit() async {
    const prefix = 'illust_search_result_';
    const searchAIKey = '${prefix}_search_ai_type';
    const searchTargetKey = '${prefix}_search_target';
    const searchSortKey = '${prefix}_search_sort';
    const recordRememberCurrentSelectionKey =
        'illust_search_result_record_remember_current_selection';
    recordRememberCurrentSelection =
        Prefer.getBool(recordRememberCurrentSelectionKey) ?? false;
    if (recordRememberCurrentSelection) {
      if (mounted) {
        setState(() {
          searchTarget = Prefer.getString(searchTargetKey) ?? search_target[0];
          selectSort = Prefer.getString(searchSortKey) ?? "date_desc";
          searchAIType = Prefer.getInt(searchAIKey) ?? 0;
        });
      }
    }
    if (mounted) {
      setState(() {
        _changeQueryParams();
        inited = true;
      });
    }
  }

  Future<void> record() async {
    const prefix = 'illust_search_result_';
    const searchAIKey = '${prefix}_search_ai_type';
    const searchTargetKey = '${prefix}_search_target';
    const searchSortKey = '${prefix}_search_sort';
    await Prefer.setString(searchTargetKey, searchTarget);
    await Prefer.setString(searchSortKey, selectSort);
    await Prefer.setInt(searchAIKey, searchAIType);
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
  ];
  static List<String> search_target = [
    "partial_match_for_tags",
    "exact_match_for_tags",
    "title_and_caption",
  ];
  String searchTarget = search_target[0];
  String selectSort = "date_desc";
  int searchAIType = 0;
  int selectStarNum = 0;
  List<int> _bookmarkNumList = [];
  bool recordRememberCurrentSelection = false;
  bool inited = false;
  // double starValue = 0.0;

  @override
  Widget build(BuildContext context) {
    return ScaffoldPage(
      header: Align(
        alignment: Alignment.centerRight,
        child: Row(
          children: [
            _buildDateRangeButton(),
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
      content: !inited
          ? const SizedBox.shrink()
          : LightingList(
              source: futureGet,
              scrollController: _scrollController,
            ),
    );
  }

  DateTimeRange? _dateTimeRange;

  String _getDatePresetLabel(BuildContext context, SearchDatePreset preset) {
    return switch (preset) {
      SearchDatePreset.none => I18n.of(context).date_preset_none,
      SearchDatePreset.day1 => I18n.of(context).date_preset_1day,
      SearchDatePreset.week1 => I18n.of(context).date_preset_1week,
      SearchDatePreset.month1 => I18n.of(context).date_preset_1month,
      SearchDatePreset.month6 => I18n.of(context).date_preset_6months,
      SearchDatePreset.year1 => I18n.of(context).date_preset_1year,
      SearchDatePreset.custom => I18n.of(context).date_preset_custom,
    };
  }

  Widget _buildDateRangeButton() {
    return DropDownButton(
      leading: Icon(
        FluentIcons.date_time,
        color: _dateTimeRange != null
            ? FluentTheme.of(context).accentColor
            : null,
      ),
      items: SearchDatePreset.values.map((preset) {
        return MenuFlyoutItem(
          text: Text(_getDatePresetLabel(context, preset)),
          onPressed: () {
            if (preset == SearchDatePreset.custom) {
              _buildShowDateRange(context);
              return;
            }
            final now = DateTime.now();
            setState(() {
              _dateTimeRange = switch (preset) {
                SearchDatePreset.none => null,
                SearchDatePreset.day1 => DateTimeRange(
                  start: now.subtract(const Duration(days: 1)),
                  end: now,
                ),
                SearchDatePreset.week1 => DateTimeRange(
                  start: now.subtract(const Duration(days: 7)),
                  end: now,
                ),
                SearchDatePreset.month1 => DateTimeRange(
                  start: now.subtract(const Duration(days: 30)),
                  end: now,
                ),
                SearchDatePreset.month6 => DateTimeRange(
                  start: now.subtract(const Duration(days: 180)),
                  end: now,
                ),
                SearchDatePreset.year1 => DateTimeRange(
                  start: now.subtract(const Duration(days: 365)),
                  end: now,
                ),
                SearchDatePreset.custom => _dateTimeRange,
              };
              _changeQueryParams();
            });
          },
        );
      }).toList(),
    );
  }

  Future<void> _buildShowDateRange(BuildContext context) async {
    final now = DateTime.now();
    final firstDate = DateTime(2007, 8);
    DateTime startDate =
        _dateTimeRange?.start ?? now.subtract(const Duration(days: 30));
    DateTime endDate = _dateTimeRange?.end ?? now;
    if (startDate.isBefore(firstDate)) startDate = firstDate;
    if (endDate.isAfter(now)) endDate = now;
    if (startDate.isAfter(endDate)) startDate = endDate;

    final result = await showDialog<DateTimeRange>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setD) {
          return ContentDialog(
            title: Text(I18n.of(context).date_preset_custom),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                DatePicker(
                  selected: startDate,
                  startDate: firstDate,
                  endDate: now,
                  onChanged: (value) {
                    setD(() {
                      startDate = value;
                      if (startDate.isAfter(endDate)) {
                        endDate = startDate;
                      }
                    });
                  },
                ),
                const SizedBox(height: 12),
                DatePicker(
                  selected: endDate,
                  startDate: firstDate,
                  endDate: now,
                  onChanged: (value) {
                    setD(() {
                      endDate = value;
                      if (endDate.isBefore(startDate)) {
                        startDate = endDate;
                      }
                    });
                  },
                ),
              ],
            ),
            actions: [
              FilledButton(
                onPressed: () {
                  Navigator.of(context).pop(
                    DateTimeRange(start: startDate, end: endDate),
                  );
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
          );
        },
      ),
    );
    if (result != null) {
      setState(() {
        _dateTimeRange = result;
        _changeQueryParams();
      });
    }
  }

  _changeQueryParams() {
    if (_starValue == 0)
      futureGet = ApiForceSource(
        futureGet: (bool e) => apiClient.getSearchIllust(
          widget.word,
          search_target: searchTarget,
          sort: selectSort,
          start_date: _dateTimeRange?.start,
          end_date: _dateTimeRange?.end,
          bookmark_num: _bookmarkNumList,
          search_ai_type: searchAIType,
        ),
      );
    else
      futureGet = ApiForceSource(
        futureGet: (bool e) => apiClient.getSearchIllust(
          '${widget.word} ${_starValue}users入り',
          search_target: searchTarget,
          sort: selectSort,
          start_date: _dateTimeRange?.start,
          end_date: _dateTimeRange?.end,
          bookmark_num: _bookmarkNumList,
          search_ai_type: searchAIType,
        ),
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
                            value: sort.indexOf(selectSort),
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
                            ],
                            onChanged: (int? index) {
                              final account = ref
                                  .read(accountStoreProvider)
                                  .now;
                              if (account != null && index == 2) {
                                if (account.isPremium == 0) {
                                  BotToast.showText(text: 'not premium');
                                  setState(() {
                                    futureGet = ApiForceSource(
                                      futureGet: (bool e) => apiClient
                                          .getPopularPreview(widget.word),
                                    );
                                  });
                                  Navigator.of(context).pop();
                                  return;
                                }
                              }
                              setS(() {
                                selectSort = sort[index!];
                              });
                            },
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.all(8.0),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(I18n.of(context).ai_generated),
                            ToggleSwitch(
                              checked: searchAIType != 1,
                              onChanged: (v) {
                                setS(() {
                                  searchAIType = !v ? 1 : 0;
                                });
                              },
                            ),
                          ],
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.all(8.0),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                I18n.of(context).remember_current_selections,
                              ),
                            ),
                            ToggleSwitch(
                              checked: recordRememberCurrentSelection,
                              onChanged: (v) async {
                                await Prefer.setBool(
                                  'illust_search_result_record_remember_current_selection',
                                  v,
                                );
                                setS(() {
                                  recordRememberCurrentSelection = v;
                                });
                              },
                            ),
                          ],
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
              if (recordRememberCurrentSelection) {
                record();
              }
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
