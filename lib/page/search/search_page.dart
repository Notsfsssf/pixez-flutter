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

import 'package:material_ui/material_ui.dart' hide SearchBar;
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:pixez/component/pixiv_image.dart';
import 'package:pixez/er/leader.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/models/tags.dart';
import 'package:pixez/page/picture/illust_lighting_page.dart';
import 'package:pixez/page/saucenao/sauce_nao_modal.dart';
import 'package:pixez/page/search/result_page.dart';
import 'package:pixez/page/search/search_bar.dart';
import 'package:pixez/page/search/suggest/search_suggestion_page.dart';
import 'package:pixez/page/search/trend_tags_store.dart';
import 'package:pixez/page/webview/saucenao_webview_page.dart';
import 'package:pixez/store/account_store.dart';
import 'package:pixez/store/tag_history_store.dart';
import 'package:pixez/store/top_store.dart';
import 'package:pixez/store/user_setting.dart';
import 'package:pixez/utils/haptic_util.dart';

class SearchPage extends ConsumerStatefulWidget {
  const SearchPage({Key? key}) : super(key: key);

  @override
  _SearchPageState createState() => _SearchPageState();
}

class _SearchPageState extends ConsumerState<SearchPage>
    with TickerProviderStateMixin, AutomaticKeepAliveClientMixin {
  String editString = "";
  late AnimationController _animationController;
  late Animation<double> animation;
  late StreamSubscription<String> _topSubscription;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _animationController.forward();
  }

  @override
  void initState() {
    _animationController = AnimationController(
      duration: const Duration(milliseconds: 500),
      vsync: this,
    );
    animation = Tween(begin: 0.0, end: 0.25).animate(_animationController);

    _tabController = TabController(length: 3, vsync: this);
    super.initState();
    ref.read(tagHistoryStoreProvider.notifier).fetch();
    ref.read(trendTagsStoreProvider.notifier).fetch();
    _topSubscription = ref.read(topStoreProvider).topStream.listen((event) {
      if (event == "400") {
        _openSearch();
      }
    });
  }

  void _openSearch() {
    if (!mounted) return;
    Navigator.push(
      context,
      PageRouteBuilder(pageBuilder: (_, __, ___) => SearchSuggestionPage()),
    );
  }

  @override
  void dispose() {
    _topSubscription.cancel();
    _animationController.dispose();
    _tabController.dispose();
    super.dispose();
  }

  Widget _buildFirstRow(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: <Widget>[
          Container(
            child: Padding(
              child: Text(
                I18n.of(context).search,
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 30.0,
                  color: Theme.of(context).textTheme.titleLarge!.color,
                ),
              ),
              padding: EdgeInsets.only(left: 16.0, bottom: 10.0),
            ),
          ),
        ],
      ),
    );
  }

  bool _tagExpand = false;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final account = ref.watch(accountStoreProvider).now;
    final trendTagsState = ref.watch(trendTagsStoreProvider);
    final tagHistoryState = ref.watch(tagHistoryStoreProvider);
    return LayoutBuilder(
      builder: (context, snapshot) {
        if (account != null)
          return NestedScrollView(
            body: _buildContent(
              context,
              snapshot,
              tagHistoryState,
              trendTagsState,
            ),
            headerSliverBuilder:
                (BuildContext context, bool innerBoxIsScrolled) {
                  return [
                    SliverToBoxAdapter(
                      child: Container(
                        height: MediaQuery.of(context).padding.top,
                      ),
                    ),
                    SliverToBoxAdapter(
                      child: SearchBar(
                        onSaucenao: () {
                          if (ref
                              .read(userSettingProvider)
                              .useSaunceNaoWebview) {
                            Leader.push(context, SauncenaoWebview());
                          } else {
                            SauceNaoModal.show(context);
                          }
                        },
                      ),
                    ),
                  ];
                },
          );
        return Column(
          children: <Widget>[
            AppBar(
              automaticallyImplyLeading: false,
              title: Text(
                I18n.of(context).search,
                style: Theme.of(context).textTheme.titleLarge,
              ),
              actions: <Widget>[
                IconButton(
                  icon: Icon(Icons.search),
                  onPressed: () {
                    Navigator.of(context, rootNavigator: true).push(
                      MaterialPageRoute(
                        builder: (context) => SearchSuggestionPage(),
                      ),
                    );
                  },
                ),
              ],
            ),
          ],
        );
      },
    );
  }

  Widget _buildContent(
    BuildContext context,
    BoxConstraints snapshot,
    TagHistoryState tagHistoryState,
    TrendTagsState trendTagsState,
  ) {
    final rowCount = max(3, (snapshot.maxWidth / 200).floor());
    return RefreshIndicator(
      onRefresh: () {
        return ref.read(trendTagsStoreProvider.notifier).fetch();
      },
      child: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(child: _buildFirstRow(context)),
          SliverToBoxAdapter(
            child: Builder(
              builder: (context) {
                if (tagHistoryState.tags
                    .where(
                      (element) => element.type == null || element.type == 0,
                    )
                    .isNotEmpty)
                  return Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16.0),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          I18n.of(context).history,
                          style: TextStyle(
                            fontSize: 16.0,
                            color: Theme.of(context)
                                .textTheme
                                .headlineSmall!
                                .color,
                          ),
                        ),
                      ],
                    ),
                  );
                else
                  return Container();
              },
            ),
          ),
          SliverPadding(
            padding: EdgeInsets.symmetric(horizontal: 8),
            sliver: SliverToBoxAdapter(
              child: Builder(
                builder: (BuildContext context) {
                  if (tagHistoryState.tags.isNotEmpty) {
                    final targetTags = tagHistoryState.tags
                        .where(
                          (element) =>
                              element.type == null || element.type == 0,
                        )
                        .toList();
                    if (targetTags.length > 20) {
                      final resultTags = targetTags.sublist(0, 12);
                      return Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 5.0),
                        child: Wrap(
                          children: [
                            for (var f in _tagExpand ? targetTags : resultTags)
                              buildActionChip(f, context),
                            ActionChip(
                              label: AnimatedSwitcher(
                                duration: Duration(milliseconds: 300),
                                transitionBuilder: (child, anim) {
                                  return ScaleTransition(
                                    child: child,
                                    scale: anim,
                                  );
                                },
                                child: Icon(
                                  !_tagExpand
                                      ? Icons.expand_more
                                      : Icons.expand_less,
                                ),
                              ),
                              padding: EdgeInsets.all(0.0),
                              onPressed: () {
                                setState(() {
                                  _tagExpand = !_tagExpand;
                                });
                              },
                            ),
                          ],
                          runSpacing: 0.0,
                          spacing: 5.0,
                        ),
                      );
                    }
                    return Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 5.0),
                      child: Wrap(
                        children: [
                          for (var f in targetTags) buildActionChip(f, context),
                        ],
                        runSpacing: 0.0,
                        spacing: 3.0,
                      ),
                    );
                  }
                  return Container();
                },
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Builder(
              builder: (context) {
                if (tagHistoryState.tags
                    .where(
                      (element) => element.type == null || element.type == 0,
                    )
                    .isNotEmpty)
                  return InkWell(
                    onTap: () {
                      HapticUtil.heavy();
                      showDialog(
                        context: context,
                        builder: (context) {
                          return AlertDialog(
                            title: Text(I18n.of(context).clean_history),
                            actions: [
                              TextButton(
                                onPressed: () {
                                  Navigator.of(context).pop();
                                },
                                child: Text(I18n.of(context).cancel),
                              ),
                              TextButton(
                                onPressed: () {
                                  ref
                                      .read(tagHistoryStoreProvider.notifier)
                                      .deleteAll();
                                  Navigator.of(context).pop();
                                },
                                child: Text(I18n.of(context).ok),
                              ),
                            ],
                          );
                        },
                      );
                    },
                    child: Center(
                      child: Padding(
                        padding: const EdgeInsets.all(8.0),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.delete_outline,
                              size: 18.0,
                              color: Theme.of(context)
                                  .textTheme
                                  .bodySmall!
                                  .color,
                            ),
                            Text(
                              I18n.of(context).clear_search_tag_history,
                              style: Theme.of(context).textTheme.bodyMedium!
                                  .copyWith(
                                    color: Theme.of(context)
                                        .textTheme
                                        .bodySmall!
                                        .color,
                                  ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                return Container();
              },
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16.0),
              child: Text(
                I18n.of(context).recommand_tag,
                style: TextStyle(
                  fontSize: 16.0,
                  color: Theme.of(context).textTheme.titleLarge!.color,
                ),
              ),
            ),
          ),
          if (trendTagsState.visibleTrendTags.isNotEmpty)
            SliverPadding(
              padding: EdgeInsets.all(8.0),
              sliver: SliverGrid(
                delegate: SliverChildBuilderDelegate((context, index) {
                  final tags = trendTagsState.visibleTrendTags;
                  return GestureDetector(
                    onTap: () {
                      Navigator.of(context, rootNavigator: true).push(
                        MaterialPageRoute(
                          builder: (_) {
                            return ResultPage(word: tags[index].tag);
                          },
                        ),
                      );
                    },
                    onLongPress: () {
                      Navigator.of(context, rootNavigator: true).push(
                        MaterialPageRoute(
                          builder: (_) {
                            return IllustLightingPage(
                              id: tags[index].illust.id,
                            );
                          },
                        ),
                      );
                    },
                    child: Card(
                      clipBehavior: Clip.antiAlias,
                      shape: const RoundedRectangleBorder(
                        borderRadius: BorderRadius.all(Radius.circular(8.0)),
                      ),
                      child: Stack(
                        children: <Widget>[
                          PixivImage(
                            tags[index].illust.imageUrls.squareMedium,
                            fit: BoxFit.cover,
                          ),
                          Opacity(
                            opacity: 0.4,
                            child: Container(
                              decoration: BoxDecoration(color: Colors.black),
                            ),
                          ),
                          Align(
                            child: Padding(
                              padding: const EdgeInsets.all(2.0),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: <Widget>[
                                  Text(
                                    "#${tags[index].tag}",
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 12,
                                    ),
                                  ),
                                  if (tags[index].translatedName != null &&
                                      tags[index].translatedName!.isNotEmpty)
                                    Text(
                                      tags[index].translatedName!,
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontSize: 10,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            alignment: Alignment.bottomCenter,
                          ),
                        ],
                      ),
                    ),
                  );
                }, childCount: trendTagsState.visibleTrendTags.length),
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: rowCount,
                ),
              ),
            ),
          SliverToBoxAdapter(
            child: Container(
              height: (MediaQuery.of(context).size.width / 3) - 16,
            ),
          ),
        ],
      ),
    );
  }

  Widget buildActionChip(TagsPersist f, BuildContext context) {
    return GestureDetector(
      onLongPress: () {
        HapticUtil.heavy();
        showDialog(
          context: context,
          builder: (context) {
            return AlertDialog(
              title: Text('${I18n.of(context).delete}?'),
              actions: [
                TextButton(
                  onPressed: () {
                    ref.read(tagHistoryStoreProvider.notifier).delete(f.id!);
                    Navigator.of(context).pop();
                  },
                  child: Text(I18n.of(context).ok),
                ),
                TextButton(
                  onPressed: () {
                    Navigator.of(context).pop();
                  },
                  child: Text(I18n.of(context).cancel),
                ),
              ],
            );
          },
        );
      },
      child: ActionChip(
        padding: EdgeInsets.all(0.0),
        label: Text(f.name, style: TextStyle(fontSize: 12.0)),
        onPressed: () {
          Navigator.of(context, rootNavigator: true).push(
            MaterialPageRoute(
              builder: (context) =>
                  ResultPage(word: f.name, translatedName: f.translatedName),
            ),
          );
        },
      ),
    );
  }

  late TabController _tabController;

  @override
  bool get wantKeepAlive => true;
}
