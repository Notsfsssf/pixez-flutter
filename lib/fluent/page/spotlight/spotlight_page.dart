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

import 'dart:math';

import 'package:easy_refresh/easy_refresh.dart';
import 'package:fluent_ui/fluent_ui.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:pixez/component/pixez_default_header.dart';
import 'package:pixez/fluent/component/spotlight_card.dart';
import 'package:pixez/utils.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/page/hello/recom/spotlight_store.dart';
import 'package:pixez/store/user_setting.dart';
import 'package:waterfall_flow/waterfall_flow.dart';

class SpotLightPage extends ConsumerStatefulWidget {
  @override
  _SpotLightPageState createState() => _SpotLightPageState();
}

class _SpotLightPageState extends ConsumerState<SpotLightPage> {
  final ScrollController _controller = ScrollController();
  final EasyRefreshController _refreshController = EasyRefreshController(
    controlFinishLoad: true,
    controlFinishRefresh: true,
  );

  @override
  void initState() {
    super.initState();
    ref.read(spotlightStoreProvider.notifier).controller = _refreshController;
    initializeScrollController(
      _controller,
      () => ref.read(spotlightStoreProvider.notifier).next(),
    );
    ref.read(spotlightStoreProvider.notifier).fetch();
  }

  @override
  void dispose() {
    ref.read(spotlightStoreProvider.notifier).controller = null;
    _controller.dispose();
    _refreshController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final articles = ref.watch(
      spotlightStoreProvider.select((s) => s.articles),
    );
    return ScaffoldPage(
      header: PageHeader(
        title: Text(I18n.of(context).spotlight),
        commandBar: CommandBar(
          mainAxisAlignment: MainAxisAlignment.end,
          primaryItems: [
            CommandBarButton(
              icon: Icon(FluentIcons.up),
              onPressed: () {
                _controller.animateTo(
                  0,
                  duration: Duration(seconds: 1),
                  curve: Curves.ease,
                );
              },
            ),
          ],
        ),
      ),
      content: EasyRefresh(
        onLoad: () => ref.read(spotlightStoreProvider.notifier).next(),
        onRefresh: () => ref.read(spotlightStoreProvider.notifier).fetch(),
        header: PixezDefault.header(context),
        refreshOnStart: true,
        controller: _refreshController,
        child: WaterfallFlow.builder(
          gridDelegate: _buildGridDelegate(context),
          controller: _controller,
          itemBuilder: (BuildContext context, int index) {
            return SpotlightCard(spotlight: articles[index]);
          },
          itemCount: articles.length,
        ),
      ),
    );
  }

  SliverWaterfallFlowDelegate _buildGridDelegate(BuildContext context) {
    final userSetting = ref.watch(userSettingProvider);
    var count = 2;
    if (MediaQuery.of(context).orientation == Orientation.portrait
        ? userSetting.crossAdapt
        : userSetting.hCrossAdapt) {
      count = _buildSliderValue(context);
    } else {
      count = (MediaQuery.of(context).orientation == Orientation.portrait)
          ? userSetting.crossCount
          : userSetting.hCrossCount;
    }
    return SliverWaterfallFlowDelegateWithFixedCrossAxisCount(
      crossAxisCount: count,
    );
  }

  int _buildSliderValue(BuildContext context) {
    final userSetting = ref.watch(userSettingProvider);
    final currentValue =
        (MediaQuery.of(context).orientation == Orientation.portrait
                ? userSetting.crossAdapterWidth
                : userSetting.hCrossAdapterWidth)
            .toDouble();
    var nowAdaptWidth = max(currentValue, 50.0);
    nowAdaptWidth = min(nowAdaptWidth, 2160.0);
    final screenWidth = MediaQuery.of(context).size.width;
    final result = max(screenWidth / nowAdaptWidth, 1.0).toInt();
    return result;
  }
}
