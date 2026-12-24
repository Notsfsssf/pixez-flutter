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
import 'dart:math';

import 'package:easy_refresh/easy_refresh.dart';
import 'package:material_ui/material_ui.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:pixez/component/illust_card.dart';
import 'package:pixez/component/pixez_default_header.dart';
import 'package:pixez/component/sort_group.dart';
import 'package:pixez/exts.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/lighting/lighting_page.dart';
import 'package:pixez/lighting/lighting_store.dart';
import 'package:pixez/network/api_client.dart';
import 'package:pixez/page/user/bookmark/tag/user_bookmark_tag_page.dart';
import 'package:pixez/page/user/works/works_page.dart';
import 'package:pixez/store/account_store.dart';
import 'package:pixez/store/mute_store.dart';
import 'package:pixez/store/top_store.dart';
import 'package:pixez/store/user_setting.dart';
import 'package:waterfall_flow/waterfall_flow.dart';

class BookmarkPage extends ConsumerStatefulWidget {
  final int id;
  final String restrict;
  final bool isNested;

  const BookmarkPage({
    Key? key,
    required this.id,
    this.restrict = "public",
    this.isNested = false,
  }) : super(key: key);

  @override
  ConsumerState<BookmarkPage> createState() => _BookmarkPageState();
}

class _BookmarkPageState extends ConsumerState<BookmarkPage> {
  late LightSource futureGet;
  String restrict = 'public';
  late ScrollController _scrollController;
  late StreamSubscription<String> subscription;
  String? currentTag;

  @override
  void initState() {
    _scrollController = ScrollController();
    restrict = widget.restrict;
    futureGet = ApiForceSource(
      futureGet: (e) => apiClient.getBookmarksIllust(widget.id, restrict, null),
    );
    super.initState();
    subscription = ref.read(topStoreProvider).topStream.listen((event) {
      if (event == "302") {
        if (_scrollController.hasClients) _scrollController.position.jumpTo(0);
      }
    });
  }

  @override
  void dispose() {
    subscription.cancel();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final accountNow = ref.watch(accountStoreProvider).now;
    if (accountNow != null) {
      if (int.parse(accountNow.userId) == widget.id) {
        return Stack(
          children: [
            LightingList(
              source: futureGet,
              scrollController: _scrollController,
              isNested: widget.isNested,
              header: Container(height: 45),
            ),
            buildTopChip(context),
          ],
        );
      }
      return LightingList(
        isNested: widget.isNested,
        scrollController: _scrollController,
        source: futureGet,
      );
    } else {
      return Container();
    }
  }

  Widget buildTopChip(BuildContext context) {
    return Align(
      alignment: Alignment.topCenter,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          SortGroup(
            children: [I18n.of(context).public, I18n.of(context).private],
            onChange: (index) {
              if (index == 0)
                setState(() {
                  futureGet = ApiForceSource(
                    futureGet: (bool e) => apiClient.getBookmarksIllust(
                      widget.id,
                      restrict = 'public',
                      currentTag,
                    ),
                  );
                });
              if (index == 1)
                setState(() {
                  futureGet = ApiForceSource(
                    futureGet: (bool e) => apiClient.getBookmarksIllust(
                      widget.id,
                      restrict = 'private',
                      currentTag,
                    ),
                  );
                });
            },
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8.0),
            child: GestureDetector(
              onTap: () async {
                final result = await Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => UserBookmarkTagPage(currentTag: currentTag),
                  ),
                );
                if (result != null) {
                  String? tag = result['tag'];
                  String restrict = result['restrict'];
                  setState(() {
                    currentTag = tag;
                    futureGet = ApiForceSource(
                      futureGet: (bool e) => apiClient.getBookmarksIllust(
                        widget.id,
                        restrict,
                        tag,
                      ),
                    );
                  });
                }
              },
              behavior: HitTestBehavior.opaque,
              child: Chip(
                label: Row(
                  children: [
                    Icon(Icons.tag, size: 18),
                    if (currentTag != null)
                      Padding(
                        padding: const EdgeInsets.only(left: 8.0),
                        child: Text(
                          currentTag!,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ),
                  ],
                ),
                backgroundColor: Theme.of(context).cardColor,
                elevation: 4.0,
                padding: EdgeInsets.all(0.0),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class BookMarkNestedPage extends ConsumerStatefulWidget {
  final int id;
  final String portal;

  /// Family key of the [lightingStoreProvider] instance that backs this tab.
  final String storeTag;

  const BookMarkNestedPage({
    Key? key,
    required this.id,
    required this.storeTag,
    required this.portal,
  }) : super(key: key);

  @override
  ConsumerState<BookMarkNestedPage> createState() => _BookMarkNestedPageState();
}

class _BookMarkNestedPageState extends ConsumerState<BookMarkNestedPage> {
  late ScrollController _scrollController;
  late EasyRefreshController _easyRefreshController;
  String restrict = 'public';
  String? currentTag;

  LightingStore get _storeNotifier =>
      ref.read(lightingStoreProvider(widget.storeTag).notifier);

  @override
  void initState() {
    _scrollController = ScrollController();
    _easyRefreshController = EasyRefreshController(
      controlFinishRefresh: true,
      controlFinishLoad: true,
    );
    super.initState();
    final notifier = ref.read(lightingStoreProvider(widget.storeTag).notifier);
    notifier.easyRefreshController = _easyRefreshController;
    Future.microtask(
      () => notifier.bind(
        ApiForceSource(
          futureGet: (e) =>
              apiClient.getBookmarksIllust(widget.id, restrict, null),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _scrollController.dispose();
    _easyRefreshController.dispose();
    super.dispose();
  }

  Widget _buildWorks(LightingState lightingState, BuildContext context) {
    final accountNow = ref.watch(accountStoreProvider).now;
    final userIsMe =
        accountNow != null && accountNow.userId == widget.id.toString();
    return SafeArea(
      top: false,
      bottom: false,
      child: Builder(
        builder: (BuildContext context) {
          return EasyRefresh.builder(
            controller: _easyRefreshController,
            onLoad: () {
              _storeNotifier.fetchNext();
            },
            onRefresh: () {
              _storeNotifier.fetch(force: true);
            },
            header: PixezDefault.header(
              context,
              position: IndicatorPosition.locator,
              safeArea: false,
            ),
            footer: PixezDefault.footer(
              context,
              position: IndicatorPosition.locator,
            ),
            childBuilder: (context, phy) {
              return CustomScrollView(
                physics: phy,
                key: PageStorageKey<String>(widget.portal),
                slivers: [
                  userIsMe
                      ? SliverPinnedOverlapInjector(
                          handle:
                              NestedScrollView.sliverOverlapAbsorberHandleFor(
                                context,
                              ),
                        )
                      : SliverOverlapInjector(
                          handle:
                              NestedScrollView.sliverOverlapAbsorberHandleFor(
                                context,
                              ),
                        ),
                  if (userIsMe)
                    SliverPersistentHeader(
                      delegate: SliverChipDelegate(
                        Container(child: Center(child: buildTopChip(context))),
                      ),
                      pinned: true,
                    ),
                  const HeaderLocator.sliver(),
                  if (lightingState.refreshing && lightingState.iStores.isEmpty)
                    SliverToBoxAdapter(
                      child: Container(
                        height: 200,
                        child: Center(child: CircularProgressIndicator()),
                      ),
                    ),
                  SliverWaterfallFlow(
                    gridDelegate: _buildGridDelegate(),
                    delegate: _buildSliverChildBuilderDelegate(
                      lightingState,
                      context,
                    ),
                  ),
                  const FooterLocator.sliver(),
                ],
              );
            },
          );
        },
      ),
    );
  }

  Widget _buildContent(LightingState lightingState, BuildContext context) {
    return lightingState.errorMessage != null && lightingState.iStores.isEmpty
        ? _buildErrorContent(lightingState, context)
        : _buildWorks(lightingState, context);
  }

  Widget _buildErrorContent(LightingState lightingState, BuildContext context) {
    return Container(
      child: Column(
        mainAxisSize: MainAxisSize.max,
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: <Widget>[
          Container(height: 50),
          Padding(
            padding: const EdgeInsets.all(8.0),
            child: Text(
              ':(',
              style: Theme.of(context).textTheme.headlineMedium,
            ),
          ),
          TextButton(
            onPressed: () {
              _storeNotifier.fetch(force: true);
            },
            child: Text(I18n.of(context).retry),
          ),
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: Text(
              (lightingState.errorMessage?.contains("400") == true
                  ? '${I18n.of(context).error_400_hint}\n ${lightingState.errorMessage}'
                  : '${lightingState.errorMessage}'),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final lightingState = ref.watch(lightingStoreProvider(widget.storeTag));
    // Re-run the mute filters below when the mute lists change.
    ref.watch(muteStoreProvider);
    return _buildContent(lightingState, context);
  }

  SliverWaterfallFlowDelegate _buildGridDelegate() {
    var count = 2;
    if (MediaQuery.of(context).orientation == Orientation.portrait
        ? ref.watch(userSettingProvider.select((state) => state.crossAdapt))
        : ref.watch(userSettingProvider.select((state) => state.hCrossAdapt))) {
      count = _buildSliderValue();
    } else {
      count = (MediaQuery.of(context).orientation == Orientation.portrait)
          ? ref.watch(userSettingProvider.select((state) => state.crossCount))
          : ref.watch(userSettingProvider.select((state) => state.hCrossCount));
    }
    return SliverWaterfallFlowDelegateWithFixedCrossAxisCount(
      crossAxisCount: count,
    );
  }

  SliverChildBuilderDelegate _buildSliverChildBuilderDelegate(
    LightingState lightingState,
    BuildContext context,
  ) {
    final iStores = lightingState.iStores
        .where((element) => !element.hateByUser(ai: false))
        .toList();
    return SliverChildBuilderDelegate((BuildContext context, int index) {
      return IllustCard(
        illusts: iStores[index],
        lightingStoreTag: widget.storeTag,
        illustsList: iStores,
      );
    }, childCount: iStores.length);
  }

  int _buildSliderValue() {
    final currentValue =
        (MediaQuery.of(context).orientation == Orientation.portrait
                ? ref.watch(
                    userSettingProvider.select(
                      (state) => state.crossAdapterWidth,
                    ),
                  )
                : ref.watch(
                    userSettingProvider.select(
                      (state) => state.hCrossAdapterWidth,
                    ),
                  ))
            .toDouble();
    var nowAdaptWidth = max(currentValue, 50.0);
    nowAdaptWidth = min(nowAdaptWidth, 2160.0);
    final screenWidth = MediaQuery.of(context).size.width;
    final result = max(screenWidth / nowAdaptWidth, 1.0).toInt();
    return result;
  }

  Widget buildTopChip(BuildContext context) {
    return Align(
      alignment: Alignment.topCenter,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          SortGroup(
            children: [I18n.of(context).public, I18n.of(context).private],
            onChange: (index) {
              if (index == 0) {
                _storeNotifier.update(
                  ApiForceSource(
                    futureGet: (bool e) => apiClient.getBookmarksIllust(
                      widget.id,
                      restrict = 'public',
                      currentTag,
                    ),
                  ),
                );
              } else if (index == 1) {
                _storeNotifier.update(
                  ApiForceSource(
                    futureGet: (bool e) => apiClient.getBookmarksIllust(
                      widget.id,
                      restrict = 'private',
                      currentTag,
                    ),
                  ),
                );
              }
            },
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8.0),
            child: InkWell(
              onTap: () async {
                final result = await Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => UserBookmarkTagPage()),
                );
                if (result != null) {
                  String? tag = result['tag'];
                  String restrict = result['restrict'];
                  setState(() {
                    currentTag = tag;
                    _storeNotifier.update(
                      ApiForceSource(
                        futureGet: (bool e) => apiClient.getBookmarksIllust(
                          widget.id,
                          restrict,
                          tag,
                        ),
                      ),
                    );
                  });
                }
              },
              child: Chip(
                label: Row(
                  children: [
                    Icon(Icons.sort),
                    Text(currentTag ?? I18n.of(context).all),
                  ],
                ),
                backgroundColor: Theme.of(context).cardColor,
                elevation: 4.0,
                padding: EdgeInsets.all(0.0),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
