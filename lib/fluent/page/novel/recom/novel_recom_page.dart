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
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:pixez/component/pixez_default_header.dart';
import 'package:pixez/er/leader.dart';
import 'package:pixez/exts.dart';
import 'package:pixez/fluent/component/pixiv_image.dart';
import 'package:pixez/fluent/page/novel/component/novel_bookmark_button.dart';
import 'package:pixez/fluent/page/novel/user/novel_users_page.dart';
import 'package:pixez/fluent/page/novel/viewer/novel_viewer.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/models/novel_recom_response.dart';
import 'package:pixez/network/api_client.dart';
import 'package:pixez/page/novel/component/novel_lighting_store.dart';
import 'package:pixez/store/mute_store.dart';

class NovelRecomPage extends ConsumerStatefulWidget {
  @override
  _NovelRecomPageState createState() => _NovelRecomPageState();
}

class _NovelRecomPageState extends ConsumerState<NovelRecomPage>
    with AutomaticKeepAliveClientMixin {
  late final String _tag = '${identityHashCode(this)}';
  late EasyRefreshController _easyRefreshController;

  @override
  void initState() {
    _easyRefreshController = EasyRefreshController(
      controlFinishLoad: true,
      controlFinishRefresh: true,
    );
    super.initState();
    Future.microtask(() {
      ref
          .read(novelLightingStoreProvider(_tag).notifier)
          .bind(
            () => apiClient.getNovelRecommended(),
            controller: _easyRefreshController,
          );
    });
  }

  @override
  void dispose() {
    _easyRefreshController.dispose();
    super.dispose();
  }

  Widget _buildFirstRow(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 10.0, left: 8.0, bottom: 10.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: <Widget>[
          Text(
            I18n.of(context).recommend,
            style: FluentTheme.of(context).typography.title,
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return EasyRefresh.builder(
      header: PixezDefault.header(context),
      onRefresh: () =>
          ref.read(novelLightingStoreProvider(_tag).notifier).fetch(),
      onLoad: () => ref.read(novelLightingStoreProvider(_tag).notifier).next(),
      controller: _easyRefreshController,
      callRefreshOverOffset: 10,
      refreshOnStart: true,
      childBuilder: (context, physics) {
        final state = ref.watch(novelLightingStoreProvider(_tag));
        return CustomScrollView(
          physics: physics,
          slivers: [
            SliverToBoxAdapter(child: _buildFirstRow(context)),
            if (state.novels.isNotEmpty) _buildSliverList(state),
          ],
        );
      },
    );
  }

  SliverList _buildSliverList(NovelLightingState state) {
    ref.watch(muteStoreProvider);
    final novels = state.novels
        .where((element) => !element.hateByUser())
        .toList();
    return SliverList(
      delegate: SliverChildBuilderDelegate((BuildContext context, int index) {
        Novel novel = novels[index];
        return _buildItem(context, novel, index);
      }, childCount: novels.length),
    );
  }

  Widget _buildItem(BuildContext context, Novel novel, int index) {
    final theme = FluentTheme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 4.0),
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
            backgroundColor: FluentTheme.of(context).scaffoldBackgroundColor,
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    flex: 5,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 8.0),
                          child: PixivImage(novel.imageUrls.medium, width: 80),
                        ),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Padding(
                                padding: const EdgeInsets.only(
                                  top: 8.0,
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
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.center,
                                  children: [
                                    GestureDetector(
                                      behavior: HitTestBehavior.opaque,
                                      onTap: () {
                                        Leader.push(
                                          context,
                                          NovelUsersPage(id: novel.user.id),
                                          icon: const Icon(FluentIcons.contact),
                                          title: Text(novel.user.name),
                                        );
                                      },
                                      child: Text(
                                        novel.user.name,
                                        maxLines: 1,
                                        style: theme.typography.caption
                                            ?.copyWith(
                                              color: theme.accentColor,
                                            ),
                                      ),
                                    ),
                                    Padding(
                                      padding: const EdgeInsets.only(left: 8),
                                      child: Row(
                                        children: [
                                          Icon(
                                            FluentIcons.text_document,
                                            size: 12,
                                            color:
                                                theme.typography.caption?.color,
                                          ),
                                          const SizedBox(width: 2),
                                          Text(
                                            '${novel.textLength}',
                                            style: theme.typography.caption,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8.0,
                                ),
                                child: Wrap(
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  spacing: 4,
                                  runSpacing: 0,
                                  children: [
                                    for (var f in novel.tags)
                                      Text(
                                        f.name,
                                        style: theme.typography.caption,
                                      ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 8.0),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      NovelBookmarkButton(novel: novel),
                      Text(
                        '${novel.totalBookmarks}',
                        style: theme.typography.caption,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  @override
  bool get wantKeepAlive => true;
}
