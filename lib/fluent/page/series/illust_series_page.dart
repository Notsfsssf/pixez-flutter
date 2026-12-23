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
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:pixez/component/null_hero.dart';
import 'package:pixez/component/pixez_default_header.dart';
import 'package:pixez/component/star_icon.dart';
import 'package:pixez/er/leader.dart';
import 'package:pixez/fluent/component/pixiv_image.dart';
import 'package:pixez/fluent/page/picture/illust_lighting_page.dart';
import 'package:pixez/fluent/page/user/users_page.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/models/illust.dart';
import 'package:pixez/page/picture/illust_store.dart';
import 'package:pixez/page/series/illust_series_notifier.dart';
import 'package:pixez/store/user_setting.dart';
import 'package:share_plus/share_plus.dart';
import 'package:waterfall_flow/waterfall_flow.dart';

class IllustSeriesPage extends StatefulHookConsumerWidget {
  final int id;

  const IllustSeriesPage({super.key, required this.id});

  @override
  ConsumerState<ConsumerStatefulWidget> createState() =>
      _IllustSeriesPageState();
}

class _IllustSeriesPageState extends ConsumerState<IllustSeriesPage> {
  @override
  Widget build(BuildContext context) {
    final model = ref.watch(
      illustSeriesStoreProvider(widget.id).select((e) => e.model),
    );
    final isLoading = ref.watch(
      illustSeriesStoreProvider(widget.id).select((e) => e.isLoading),
    );
    final coverImageUrl = model?.illustSeriesDetail?.coverImageUrls?.medium;
    final caption = model?.illustSeriesDetail?.caption;
    final illusts = ref.watch(
      illustSeriesStoreProvider(widget.id).select((e) => e.illusts),
    );
    final watchListAdded = ref.watch(
      illustSeriesStoreProvider(widget.id).select((e) => e.watchlistAdded),
    );
    final errorMessage = ref.watch(
      illustSeriesStoreProvider(widget.id).select((e) => e.errorMessage),
    );
    final profileUrl =
        model?.illustSeriesDetail?.user?.profileImageUrls?.medium;
    final controller = ref
        .read(illustSeriesStoreProvider(widget.id).notifier)
        .controller;

    useEffect(() {
      Future.delayed(Duration.zero, () {
        ref.read(illustSeriesStoreProvider(widget.id).notifier).fetch();
      });
      return null;
    }, []);

    return ScaffoldPage(
      header: PageHeader(
        title: Text(model?.illustSeriesDetail?.title ?? ''),
        commandBar: CommandBar(
          mainAxisAlignment: MainAxisAlignment.end,
          primaryItems: [
            CommandBarButton(
              icon: const Icon(FluentIcons.share),
              onPressed: () {
                final userId = model?.illustSeriesDetail?.user?.id;
                final seriesId = model?.illustSeriesDetail?.id;
                if (userId != null && seriesId != null) {
                  final link =
                      "https://www.pixiv.net/user/$userId/series/$seriesId";
                  SharePlus.instance.share(ShareParams(text: link));
                }
              },
            ),
          ],
        ),
      ),
      content: isLoading
          ? const Center(child: ProgressRing())
          : errorMessage != null
          ? _buildErrorContent(context, errorMessage)
          : EasyRefresh.builder(
              controller: controller,
              header: PixezDefault.header(context),
              footer: PixezDefault.footer(context),
              onRefresh: () async {
                await ref
                    .read(illustSeriesStoreProvider(widget.id).notifier)
                    .fetch();
              },
              onLoad: () async {
                await ref
                    .read(illustSeriesStoreProvider(widget.id).notifier)
                    .loadMore();
              },
              childBuilder: (context, physics) {
                return CustomScrollView(
                  physics: physics,
                  slivers: [
                    SliverToBoxAdapter(
                      child: Column(
                        children: [
                          SizedBox(
                            height: 140,
                            child: coverImageUrl == null
                                ? const SizedBox.shrink()
                                : PixivImage(
                                    coverImageUrl,
                                    fit: BoxFit.cover,
                                    width: double.infinity,
                                  ),
                          ),
                          const SizedBox(height: 8),
                          Container(
                            alignment: Alignment.center,
                            margin: const EdgeInsets.symmetric(horizontal: 16),
                            child: Text(
                              model?.illustSeriesDetail?.title ?? "",
                              style: FluentTheme.of(context).typography.subtitle,
                            ),
                          ),
                          const SizedBox(height: 4),
                          GestureDetector(
                            onTap: () {
                              Leader.push(
                                context,
                                UsersPage(
                                  id: model?.illustSeriesDetail?.user?.id ?? 0,
                                ),
                                icon: const Icon(FluentIcons.account_management),
                                title: Text(
                                  model?.illustSeriesDetail?.user?.name ?? '',
                                ),
                              );
                            },
                            behavior: HitTestBehavior.opaque,
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                if (profileUrl != null) ...[
                                  ClipOval(
                                    child: PixivImage(
                                      profileUrl,
                                      width: 24,
                                      height: 24,
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                ],
                                Text(
                                  model?.illustSeriesDetail?.user?.name ?? "",
                                  style: FluentTheme.of(context).typography.body,
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 12),
                          watchListAdded
                              ? Button(
                                  onPressed: () {
                                    ref
                                        .read(
                                          illustSeriesStoreProvider(widget.id)
                                              .notifier,
                                        )
                                        .removeWatchlist();
                                  },
                                  child: Text(I18n.of(context).watchlist_added),
                                )
                              : FilledButton(
                                  onPressed: () {
                                    ref
                                        .read(
                                          illustSeriesStoreProvider(widget.id)
                                              .notifier,
                                        )
                                        .addWatchlist();
                                  },
                                  child: Text(I18n.of(context).add_to_watchlist),
                                ),
                          const SizedBox(height: 12),
                          if (caption != null && caption.isNotEmpty)
                            Container(
                              alignment: Alignment.center,
                              margin: const EdgeInsets.symmetric(horizontal: 16),
                              child: Text(
                                caption,
                                style: FluentTheme.of(context).typography.body,
                              ),
                            ),
                          const SizedBox(height: 12),
                        ],
                      ),
                    ),
                    if (illusts.isNotEmpty)
                      SliverPadding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        sliver: SliverWaterfallFlow.count(
                          crossAxisCount: 2,
                          mainAxisSpacing: 12,
                          crossAxisSpacing: 12,
                          children: [
                            for (var illust in illusts)
                              IllustSeriesItem(illusts: illust),
                          ],
                        ),
                      ),
                  ],
                );
              },
            ),
    );
  }

  Widget _buildErrorContent(BuildContext context, String errorMessage) {
    return Center(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        mainAxisAlignment: MainAxisAlignment.center,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.all(8.0),
            child: Text(':(', style: FluentTheme.of(context).typography.title),
          ),
          Text(errorMessage, maxLines: 5),
          const SizedBox(height: 8),
          FilledButton(
            onPressed: () {
              ref.read(illustSeriesStoreProvider(widget.id).notifier).fetch();
            },
            child: Text(I18n.of(context).refresh),
          ),
        ],
      ),
    );
  }
}

class IllustSeriesItem extends ConsumerWidget {
  final Illusts illusts;
  const IllustSeriesItem({super.key, required this.illusts});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final starState = ref.watch(
      illustStoreProvider(illusts.id, illusts).select((e) => e.state),
    );
    return GestureDetector(
      onTap: () {
        Leader.push(
          context,
          IllustLightingPage(
            id: illusts.id,
            illusts: illusts,
            heroString: "illust_series_${illusts.id}",
          ),
          icon: const Icon(FluentIcons.picture),
          title: Text(illusts.title),
        );
      },
      child: Column(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Stack(
              children: [
                NullHero(
                  tag: "illust_series_${illusts.id}",
                  child: PixivImage(
                    illusts.imageUrls.large,
                    fit: BoxFit.fitWidth,
                    width: double.infinity,
                  ),
                ),
                if (illusts.metaPages.isNotEmpty)
                  Positioned(
                    top: 0,
                    right: 0,
                    child: Padding(
                      padding: const EdgeInsets.all(4.0),
                      child: Container(
                        decoration: const BoxDecoration(
                          color: Color(0x42000000),
                          borderRadius: BorderRadius.all(Radius.circular(4.0)),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            vertical: 2.0,
                            horizontal: 4.0,
                          ),
                          child: Text(
                            illusts.metaPages.length.toString(),
                            style: const TextStyle(color: Colors.white),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 2),
          Container(
            alignment: Alignment.centerLeft,
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    illusts.title,
                    style: FluentTheme.of(context).typography.body,
                  ),
                ),
                GestureDetector(
                  onTap: () async {
                    ref
                        .read(illustStoreProvider(illusts.id, illusts).notifier)
                        .star(
                          restrict:
                              ref.read(userSettingProvider).defaultPrivateLike
                              ? "private"
                              : "public",
                        );
                  },
                  child: StarIcon(state: starState),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
