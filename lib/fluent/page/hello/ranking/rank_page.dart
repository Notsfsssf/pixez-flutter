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
import 'package:pixez/i18n.dart';
import 'package:pixez/page/hello/ranking/rank_store.dart';
import 'package:pixez/fluent/page/hello/ranking/ranking_mode/rank_mode_page.dart';
import 'package:pixez/store/top_store.dart';
import 'package:pixez/store/user_setting.dart';

class RankPage extends ConsumerStatefulWidget {
  const RankPage({super.key});

  @override
  _RankPageState createState() => _RankPageState();
}

class _RankPageState extends ConsumerState<RankPage>
    with AutomaticKeepAliveClientMixin {
  // Must match the order of I18n mode_list and what RankStore saves.
  List<String> get modeList =>
      ref.read(rankStoreProvider.notifier).intialModeList;
  var boolList = Map<int, bool>();
  late DateTime nowDate;
  late StreamSubscription<String> subscription;
  String? dateTime;

  GlobalKey appBarKey = GlobalKey();
  ValueNotifier<double?> appBarHeightNotifier = ValueNotifier(null);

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

    Future.delayed(Duration.zero, () {
      final rankState = ref.read(rankStoreProvider);
      if (rankState.inChoice || rankState.modeList.isEmpty) {
        final rankListMean = I18n.of(context).mode_list.split(' ');
        _choicePage(context, rankListMean);
      }
    });
  }

  String toRequestDate(DateTime dateTime) {
    return "${dateTime.year}-${dateTime.month}-${dateTime.day}";
  }

  DateTime nowDateTime = DateTime.now();
  int index = 0;
  int tapCount = 0;

  // 获取AppBar的高度，方便实现动画
  Future<double> initAppBarHeight() async {
    Size? appBarSize = appBarKey.currentContext
        ?.findRenderObject()
        ?.paintBounds
        .size;
    if (appBarSize != null) {
      return appBarSize.height;
    } else {
      return 0;
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final rankListMean = I18n.of(context).mode_list.split(' ');
    final rankState = ref.watch(rankStoreProvider);
    if (rankState.inChoice) {
      return Container(
        child: Center(
          child: FilledButton(
            child: Text(I18n.of(context).choice_you_like),
            onPressed: () => _choicePage(context, rankListMean),
          ),
        ),
      );
    }
    if (rankState.modeList.isNotEmpty) {
      var list = I18n.of(context).mode_list.split(' ');
      List<String> titles = [];
      for (var i = 0; i < rankState.modeList.length; i++) {
        int index = modeList.indexOf(rankState.modeList[i]);
        if (index < 0) {
          debugPrint(rankState.modeList[i] + ' is -1');
          continue;
        }
        titles.add(list[index]);
      }
      return NavigationView(
        pane: NavigationPane(
          header: IconButton(
            icon: Icon(WindowsIcons.return_to_window),
            onPressed: () {
              ref.read(rankStoreProvider.notifier).reset();
              _choicePage(context, rankListMean);
            },
          ),
          selected: index,
          onChanged: (value) => setState(() => index = value),
          displayMode: PaneDisplayMode.top,
          items: [
            for (int i = 0; i < titles.length; i++)
              PaneItem(
                icon: Icon(FluentIcons.context_menu),
                title: Text(titles[i]),
                body: RankModePage(
                  date: dateTime,
                  mode: rankState.modeList[i],
                  index: i,
                ),
              ),
          ],
          footerItems: [
            PaneItemWidgetAdapter(
              child: CalendarDatePicker(
                initialStart: nowDateTime,
                onSelectionChanged: (value) {
                  nowDateTime = value.selectedDates[0];
                  this.dateTime = toRequestDate(nowDateTime);
                },
                locale: ref.watch(userSettingProvider.select((s) => s.locale)),
                minDate: DateTime(2007, 8),
                //pixiv于2007年9月10日由上谷隆宏等人首次推出第一个测试版...
                maxDate: DateTime.now(),
              ),
            ),
          ],
        ),
      );
    } else {
      return Container(
        child: Center(
          child: FilledButton(
            child: Text(I18n.of(context).choice_you_like),
            onPressed: () => _choicePage(context, rankListMean),
          ),
        ),
      );
    }
  }

  void _choicePage(BuildContext context, List<String> rankListMean) {
    showDialog(
      context: context,
      useRootNavigator: false,
      builder: (context) => ContentDialog(
        title: Text(I18n.of(context).choice_you_like),
        content: StatefulBuilder(
          builder: (context, setState) => SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (var value in rankListMean)
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8.0,
                      vertical: 2.0,
                    ),
                    child: Checkbox(
                      content: Text(value),
                      checked: _rankFilters.contains(value),
                      onChanged: (v) {
                        boolList[rankListMean.indexOf(value)] = v ?? false;
                        if (v ?? false) {
                          setState(() {
                            _rankFilters.add(value);
                          });
                        } else {
                          setState(() {
                            _rankFilters.remove(value);
                          });
                        }
                      },
                    ),
                  ),
              ],
            ),
          ),
        ),
        actions: [
          FilledButton(
            child: Text(I18n.of(context).ok),
            onPressed: () async {
              await ref.read(rankStoreProvider.notifier).saveChange(boolList);
              ref.read(rankStoreProvider.notifier).setInChoice(false);
              Navigator.of(context).pop();
            },
          ),
        ],
      ),
    );
  }

  List<String> _rankFilters = [];

  @override
  bool get wantKeepAlive => true;
}
