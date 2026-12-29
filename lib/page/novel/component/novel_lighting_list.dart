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
import 'package:pixez/lighting/client_popular_sort.dart';
import 'package:pixez/lighting/lighting_store.dart';
import 'package:pixez/models/novel_recom_response.dart';
import 'package:pixez/page/novel/component/novel_bookmark_button.dart';
import 'package:pixez/page/novel/component/novel_lighting_store.dart';
import 'package:pixez/page/novel/user/novel_users_page.dart';
import 'package:pixez/page/novel/viewer/novel_viewer.dart';
import 'package:pixez/exts.dart';
import 'package:pixez/store/mute_store.dart';

class NovelLightingList extends ConsumerStatefulWidget {
  final FutureGet futureGet;
  final ClientSortSpec? clientSort;
  final bool? isNested;

  const NovelLightingList({
    Key? key,
    required this.futureGet,
    this.clientSort,
    this.isNested,
  }) : super(key: key);

  @override
  _NovelLightingListState createState() => _NovelLightingListState();
}

class _NovelLightingListState extends ConsumerState<NovelLightingList> {
  late EasyRefreshController _easyRefreshController;
  late final String _tag = '${identityHashCode(this)}';
  late bool _isNested;

  @override
  void initState() {
    _isNested = widget.isNested ?? false;
    _easyRefreshController = EasyRefreshController(
      controlFinishLoad: true,
      controlFinishRefresh: true,
    );
    super.initState();
    Future.microtask(() {
      ref
          .read(novelLightingStoreProvider(_tag).notifier)
          .bind(
            widget.futureGet,
            controller: _easyRefreshController,
            clientSort: widget.clientSort,
          );
    });
  }

  @override
  void didUpdateWidget(NovelLightingList oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.futureGet != widget.futureGet ||
        oldWidget.clientSort != widget.clientSort) {
      // Defer out of the build phase: riverpod forbids provider writes from
      // didUpdateWidget.
      Future.microtask(() {
        if (!mounted) return;
        ref
            .read(novelLightingStoreProvider(_tag).notifier)
            .bind(
              widget.futureGet,
              controller: _easyRefreshController,
              clientSort: widget.clientSort,
            );
      });
    }
  }

  @override
  void dispose() {
    _easyRefreshController.dispose();
    super.dispose();
  }

  Widget _buildBody(BuildContext context, NovelLightingState state) {
    ref.watch(muteStoreProvider);
    if (state.errorMessage != null) {
      return Container(
        child: Column(
          mainAxisSize: MainAxisSize.max,
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.all(8.0),
              child: Text(
                ':(',
                style: Theme.of(context).textTheme.headlineMedium,
              ),
            ),
            TextButton(
              onPressed: () {
                ref.read(novelLightingStoreProvider(_tag).notifier).fetch();
              },
              child: Text(I18n.of(context).retry),
            ),
            Padding(
              padding: const EdgeInsets.all(16.0),
              child: Text('${state.errorMessage}'),
            ),
          ],
        ),
      );
    }
    return state.scanning
        ? _buildScanBanner(context, state)
        : _buildListBody(context, state);
  }

  /// Shown in place of the list while the store scans the popular-sort window
  /// (client-side ranking without premium, see NovelLightingStore._runClientSort).
  Widget _buildScanBanner(BuildContext context, NovelLightingState state) {
    final target = widget.clientSort?.targetCount ?? state.scannedCount;
    return Center(
      child: Padding(
        padding: EdgeInsets.all(24.0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            LinearProgressIndicator(
              value: target > 0
                  ? (state.scannedCount / target).clamp(0.0, 1.0)
                  : null,
            ),
            SizedBox(height: 12.0),
            Text(
              target < 0
                  ? I18n.of(context).scanning_popular_unlimited(
                      state.scannedCount,
                    )
                  : I18n.of(context).scanning_popular(
                      state.scannedCount,
                      target,
                    ),
            ),
            SizedBox(height: 12.0),
            TextButton(
              onPressed: () => ref
                  .read(novelLightingStoreProvider(_tag).notifier)
                  .finishScan(),
              child: Text(I18n.of(context).show_now),
            ),
          ],
        ),
      ),
    );
  }

  ListView _buildListBody(BuildContext context, NovelLightingState state) {
    final novels = state.novels
        .where((element) => !element.hateByUser())
        .toList();
    return ListView.builder(
      padding: EdgeInsets.all(0),
      itemBuilder: (context, index) {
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
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.center,
                                  children: [
                                    GestureDetector(
                                      behavior: HitTestBehavior.opaque,
                                      onTap: () {
                                        Navigator.of(
                                          context,
                                          rootNavigator: true,
                                        ).push(
                                          MaterialPageRoute(
                                            builder: (_) => NovelUsersPage(
                                              id: novel.user.id,
                                            ),
                                          ),
                                        );
                                      },
                                      child: Text(
                                        novel.user.name,
                                        maxLines: 1,
                                        style: Theme.of(context)
                                            .textTheme
                                            .bodySmall!
                                            .copyWith(
                                              color: Theme.of(context)
                                                  .colorScheme
                                                  .secondary,
                                            ),
                                      ),
                                    ),
                                    Padding(
                                      padding: EdgeInsets.only(left: 8),
                                      child: Row(
                                        children: [
                                          Icon(
                                            Icons.article,
                                            size: 12,
                                            color: Theme.of(context)
                                                .textTheme
                                                .labelSmall!
                                                .color,
                                          ),
                                          SizedBox(width: 2),
                                          Text(
                                            '${novel.textLength}',
                                            style: Theme.of(context)
                                                .textTheme
                                                .labelSmall,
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
      },
      itemCount: novels.length,
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(novelLightingStoreProvider(_tag));
    return EasyRefresh(
      onLoad: () => ref.read(novelLightingStoreProvider(_tag).notifier).next(),
      onRefresh: () =>
          ref.read(novelLightingStoreProvider(_tag).notifier).fetch(),
      refreshOnStart: _isNested ? false : true,
      controller: _easyRefreshController,
      header: PixezDefault.header(context),
      child: _buildBody(context, state),
    );
  }
}
