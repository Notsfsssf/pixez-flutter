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

import 'package:easy_refresh/easy_refresh.dart';
import 'package:fluent_ui/fluent_ui.dart';
import 'package:pixez/er/leader.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:pixez/exts.dart';
import 'package:pixez/fluent/component/pixiv_image.dart';
import 'package:pixez/fluent/page/novel/component/novel_bookmark_button.dart';
import 'package:pixez/fluent/page/novel/viewer/novel_viewer.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/models/novel_recom_response.dart';
import 'package:pixez/network/api_client.dart';
import 'package:pixez/page/novel/component/novel_lighting_store.dart';
import 'package:pixez/store/account_store.dart';
import 'package:pixez/store/mute_store.dart';

class NovelUserBookmarkPage extends ConsumerStatefulWidget {
  final int id;
  final String tag;

  const NovelUserBookmarkPage({super.key, required this.id, required this.tag});

  @override
  ConsumerState<NovelUserBookmarkPage> createState() =>
      _NovelUserBookmarkPageState();
}

class _NovelUserBookmarkPageState extends ConsumerState<NovelUserBookmarkPage> {
  String restrict = 'public';
  late EasyRefreshController _easyRefreshController;

  @override
  void initState() {
    _easyRefreshController = EasyRefreshController(
      controlFinishLoad: true,
      controlFinishRefresh: true,
    );
    super.initState();
    Future.microtask(() {
      rebindSource();
    });
  }

  void rebindSource() {
    ref
        .read(novelLightingStoreProvider(widget.tag).notifier)
        .bind(
          () => apiClient.getUserBookmarkNovel(widget.id, restrict),
          controller: _easyRefreshController,
        );
  }

  @override
  void dispose() {
    _easyRefreshController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final account = ref.watch(accountStoreProvider).now;
    final state = ref.watch(novelLightingStoreProvider(widget.tag));
    ref.watch(muteStoreProvider);
    final novels = state.novels
        .where((element) => !element.hateByUser())
        .toList();
    final userIsMe = account != null && account.userId == widget.id.toString();

    return EasyRefresh.builder(
      controller: _easyRefreshController,
      onLoad: () {
        ref.read(novelLightingStoreProvider(widget.tag).notifier).next();
      },
      onRefresh: () {
        ref.read(novelLightingStoreProvider(widget.tag).notifier).fetch();
      },
      childBuilder: (_, phy) {
        return CustomScrollView(
          physics: phy,
          key: const PageStorageKey("novel_bookmark"),
          slivers: [
            if (userIsMe)
              SliverToBoxAdapter(
                child: Align(
                  alignment: Alignment.centerRight,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8.0,
                      vertical: 4.0,
                    ),
                    child: DropDownButton(
                      leading: const Icon(FluentIcons.list),
                      title: Text(
                        restrict == 'public'
                            ? I18n.of(context).public
                            : I18n.of(context).private,
                      ),
                      items: [
                        MenuFlyoutItem(
                          text: Text(I18n.of(context).public),
                          onPressed: () {
                            setState(() {
                              restrict = "public";
                            });
                            rebindSource();
                          },
                        ),
                        MenuFlyoutItem(
                          text: Text(I18n.of(context).private),
                          onPressed: () {
                            setState(() {
                              restrict = "private";
                            });
                            rebindSource();
                          },
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            _buildListBody(novels),
          ],
        );
      },
    );
  }

  Widget _buildListBody(List<Novel> novels) {
    final theme = FluentTheme.of(context);
    return SliverList(
      delegate: SliverChildBuilderDelegate((context, index) {
        Novel novel = novels[index];
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 2.0),
          child: HoverButton(
            onPressed: () {
              Leader.push(
                context,
                NovelViewerPage(id: novel.id, novel: novel),
                icon: const Icon(FluentIcons.reading_mode),
                title: Text(novel.title),
              );
            },
            builder: (context, states) {
              return Card(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      flex: 5,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          PixivImage(novel.imageUrls.medium, width: 80),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Padding(
                                  padding: const EdgeInsets.only(
                                    top: 4.0,
                                    left: 8.0,
                                  ),
                                  child: Text(
                                    novel.title,
                                    overflow: TextOverflow.ellipsis,
                                    style: theme.typography.bodyStrong,
                                    maxLines: 3,
                                  ),
                                ),
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8.0,
                                  ),
                                  child: Text(
                                    novel.user.name,
                                    maxLines: 1,
                                    style: theme.typography.caption?.copyWith(
                                      color: theme.accentColor,
                                    ),
                                  ),
                                ),
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8.0,
                                    vertical: 4.0,
                                  ),
                                  child: Wrap(
                                    crossAxisAlignment:
                                        WrapCrossAlignment.center,
                                    spacing: 4,
                                    runSpacing: 2,
                                    children: [
                                      for (var f in novel.tags)
                                        Text(
                                          f.name,
                                          style: theme.typography.caption,
                                        ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      flex: 1,
                      child: Column(
                        mainAxisSize: MainAxisSize.max,
                        children: [
                          NovelBookmarkButton(novel: novel),
                          Text(
                            '${novel.totalBookmarks}',
                            style: theme.typography.caption,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        );
      }, childCount: novels.length),
    );
  }
}
