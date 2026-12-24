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
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/page/hello/ranking/ranking_mode/rank_mode_page.dart';
import 'package:pixez/page/hello/ranking/rank_store.dart';
import 'package:pixez/store/fullscreen_store.dart';
import 'package:pixez/store/top_store.dart';
import 'package:pixez/store/user_setting.dart';
import 'package:pixez/utils/haptic_util.dart';

class RankPage extends ConsumerStatefulWidget {
  RankPage({Key? key});

  @override
  _RankPageState createState() => _RankPageState();
}

class _RankPageState extends ConsumerState<RankPage>
    with AutomaticKeepAliveClientMixin {
  final modeList = [
    "day",
    "day_male",
    "day_female",
    "week_original",
    "week_rookie",
    "week",
    "month",
    "day_ai",
    "day_r18_ai",
    "day_r18",
    "day_male_r18",
    "day_female_r18",
    "week_r18",
    "week_r18g",
  ];
  var boolList = Map<int, bool>();
  late DateTime nowDate;
  late StreamSubscription<String> subscription;
  String? dateTime;

  @override
  void dispose() {
    subscription.cancel();
    super.dispose();
  }

  @override
  void initState() {
    nowDate = DateTime.now();
    Future.microtask(() => ref.read(rankStoreProvider.notifier).init());
    int i = 0;
    modeList.forEach((element) {
      boolList[i] = false;
      i++;
    });
    super.initState();
    subscription = ref.read(topStoreProvider).topStream.listen((event) {
      if (event == "200") {
        ref.read(topStoreProvider).setTop((201 + index).toString());
      }
    });
  }

  String? toRequestDate(DateTime dateTime) {
    return "${dateTime.year}-${dateTime.month}-${dateTime.day}";
  }

  DateTime nowDateTime = DateTime.now();
  int index = 0;
  int tapCount = 0;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final rankListMean = I18n.of(context).mode_list.split(' ');
    final rankState = ref.watch(rankStoreProvider);
    final fullscreen = ref.watch(fullScreenStoreProvider);
    if (rankState.inChoice) {
      return _buildChoicePage(context, rankListMean);
    }
    if (rankState.modeList.isNotEmpty) {
      var list = I18n.of(context).mode_list.split(' ');
      List<String> titles = [];
      for (var i = 0; i < rankState.modeList.length; i++) {
        int index = modeList.indexOf(rankState.modeList[i]);
        titles.add(list[index]);
      }
      return DefaultTabController(
        length: rankState.modeList.length,
        child: Column(
          children: <Widget>[
            AnimatedContainer(
              duration: Duration(milliseconds: 400),
              height: !fullscreen
                  ? (kToolbarHeight + MediaQuery.of(context).padding.top)
                  : 0,
              child: AppBar(
                title: TabBar(
                  onTap: (i) {
                    HapticUtil.selectionClick();
                    setState(() {
                      this.index = i;
                    });
                  },
                  tabAlignment: TabAlignment.start,
                  indicatorSize: TabBarIndicatorSize.label,
                  isScrollable: true,
                  tabs: <Widget>[for (var i in titles) Tab(text: i)],
                ),
                actions: <Widget>[
                  if (Platform.isAndroid)
                    IconButton(
                      icon: Icon(Icons.fullscreen),
                      onPressed: () {
                        ref.read(fullScreenStoreProvider.notifier).toggle();
                      },
                    ),
                  Visibility(
                    visible: index < rankState.modeList.length,
                    child: IconButton(
                      icon: Icon(Icons.date_range),
                      onPressed: () async {
                        await _showTimePicker(context);
                      },
                    ),
                  ),
                  IconButton(
                    icon: Icon(Icons.undo),
                    onPressed: () {
                      ref.read(rankStoreProvider.notifier).reset();
                    },
                  ),
                ],
              ),
            ),
            Expanded(
              child: TabBarView(
                children: [
                  for (var element in rankState.modeList)
                    RankModePage(
                      date: dateTime,
                      mode: element,
                      index: rankState.modeList.indexOf(element),
                    ),
                ],
              ),
            ),
          ],
        ),
      );
    } else {
      return _buildChoicePage(context, rankListMean);
    }
  }

  Widget _buildChoicePage(BuildContext context, List<String> rankListMean) {
    return Container(
      child: Column(
        children: <Widget>[
          AppBar(
            elevation: 0.0,
            title: Text(I18n.of(context).choice_you_like),
            actions: <Widget>[
              IconButton(
                icon: Icon(Icons.save),
                onPressed: () async {
                  await ref
                      .read(rankStoreProvider.notifier)
                      .saveChange(boolList);
                  ref.read(rankStoreProvider.notifier).setInChoice(false);
                },
              ),
            ],
          ),
          Expanded(
            child: Padding(
              padding: EdgeInsets.all(8.0),
              child: Wrap(
                spacing: 4,
                children: [
                  for (var e in rankListMean)
                    FilterChip(
                      label: Text(e),
                      selected: _rankFilters.contains(e),
                      onSelected: (v) {
                        boolList[rankListMean.indexOf(e)] = v;
                        if (v) {
                          setState(() {
                            _rankFilters.add(e);
                          });
                        } else {
                          setState(() {
                            _rankFilters.remove(e);
                          });
                        }
                      },
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  List<String> _rankFilters = [];

  Future _showTimePicker(BuildContext context) async {
    var nowdate = DateTime.now();
    var date = await showDatePicker(
      context: context,
      initialDate: nowDateTime,
      locale: ref.read(userSettingProvider).locale,
      firstDate: DateTime(2007, 8),
      //pixiv于2007年9月10日由上谷隆宏等人首次推出第一个测试版...
      lastDate: nowdate,
    );
    if (date != null && mounted) {
      nowDateTime = date;
      setState(() {
        this.dateTime = toRequestDate(date);
      });
    }
  }

  @override
  bool get wantKeepAlive => true;
}
