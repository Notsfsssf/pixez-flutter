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
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pixez/component/pixez_default_header.dart';
import 'package:pixez/component/pixiv_image.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/models/novel_recom_response.dart';
import 'package:pixez/network/api_client.dart';
import 'package:pixez/page/novel/component/novel_bookmark_button.dart';
import 'package:pixez/page/novel/component/novel_lighting_store.dart';
import 'package:pixez/page/novel/viewer/novel_viewer.dart';
import 'package:pixez/page/user/works/works_page.dart';
import 'package:pixez/exts.dart';
import 'package:pixez/store/account_store.dart';
import 'package:pixez/store/mute_store.dart';

class NovelUserBookmarkPage extends ConsumerStatefulWidget {
  final int id;
  final String tag;

  NovelUserBookmarkPage({required this.id, required this.tag});

  @override
  _NovelUserBookmarkPageState createState() => _NovelUserBookmarkPageState();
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
    return SafeArea(
      top: false,
      bottom: false,
      child: Builder(
        builder: (context) {
          return EasyRefresh.builder(
            controller: _easyRefreshController,
            onLoad: () {
              ref.read(novelLightingStoreProvider(widget.tag).notifier).next();
            },
            onRefresh: () {
              ref.read(novelLightingStoreProvider(widget.tag).notifier).fetch();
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
            childBuilder: (_, phy) {
              final userIsMe =
                  account != null && account.userId == widget.id.toString();
              return CustomScrollView(
                physics: phy,
                key: PageStorageKey("novel_bookmark"),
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
                        Container(
                          child: Center(
                            child: IconButton(
                              icon: Icon(Icons.list),
                              onPressed: () {
                                _buildShowModalBottomSheet(context);
                              },
                            ),
                          ),
                        ),
                      ),
                      pinned: true,
                    ),
                  const HeaderLocator.sliver(),
                  _buildListBody(novels),
                  const FooterLocator.sliver(),
                ],
              );
            },
          );
        },
      ),
    );
  }

  _buildListBody(List<Novel> novels) {
    return SliverList(
      delegate: SliverChildBuilderDelegate((context, index) {
        Novel novel = novels[index];
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4.0),
          child: InkWell(
            onTap: () {
              Navigator.of(context, rootNavigator: true).push(
                MaterialPageRoute(
                  builder: (BuildContext context) =>
                      NovelViewerPage(id: novel.id, novel: novel),
                ),
              );
            },
            child: Card(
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
                                  style: Theme.of(context).textTheme.bodyLarge,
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
                                  style: Theme.of(context).textTheme.bodySmall!
                                      .copyWith(
                                        color: Theme.of(context)
                                            .colorScheme
                                            .secondary,
                                      ),
                                ),
                              ),
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8.0,
                                ),
                                child: Wrap(
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  spacing: 2,
                                  runSpacing: 0,
                                  children: [
                                    for (var f in novel.tags)
                                      Padding(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 1,
                                        ),
                                        child: Text(
                                          f.name,
                                          style: Theme.of(context)
                                              .textTheme
                                              .bodySmall,
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                              Container(height: 8.0),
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
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      }, childCount: novels.length),
    );
  }

  Future _buildShowModalBottomSheet(BuildContext context) {
    return showModalBottomSheet(
      context: context,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16.0)),
      ),
      builder: (context) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              ListTile(
                title: Text(I18n.of(context).public),
                onTap: () {
                  setState(() {
                    restrict = "public";
                  });
                  rebindSource();
                  Navigator.of(context).pop();
                },
              ),
              ListTile(
                title: Text(I18n.of(context).private),
                onTap: () {
                  setState(() {
                    restrict = "private";
                  });
                  rebindSource();
                  Navigator.of(context).pop();
                },
              ),
            ],
          ),
        );
      },
    );
  }
}
