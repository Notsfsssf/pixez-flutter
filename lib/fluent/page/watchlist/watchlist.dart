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
import 'package:pixez/component/pixez_default_header.dart';
import 'package:pixez/er/leader.dart';
import 'package:pixez/exts.dart';
import 'package:pixez/fluent/component/pixiv_image.dart';
import 'package:pixez/fluent/page/picture/illust_lighting_page.dart';
import 'package:pixez/fluent/page/series/illust_series_page.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/models/watchlist_manga_model.dart';
import 'package:pixez/page/watchlist/watchlist_notifier.dart';

class WatchlistPage extends StatefulHookConsumerWidget {
  const WatchlistPage({super.key});

  @override
  ConsumerState<ConsumerStatefulWidget> createState() => _State();
}

class _State extends ConsumerState<WatchlistPage> {
  @override
  Widget build(BuildContext context) {
    final controller = ref.watch(watchlistStoreProvider.notifier).controller;
    final mangaSeries = ref.watch(
      watchlistStoreProvider.select((e) => e.mangaSeries),
    );
    useEffect(() {
      Future.delayed(Duration.zero, () {
        ref.read(watchlistStoreProvider.notifier).fetch();
      });
      return null;
    }, []);
    return EasyRefresh.builder(
      controller: controller,
      header: PixezDefault.header(context),
      footer: PixezDefault.footer(context),
      onRefresh: () async {
        await ref.read(watchlistStoreProvider.notifier).fetch();
      },
      onLoad: () async {
        await ref.read(watchlistStoreProvider.notifier).loadMore();
      },
      childBuilder: (context, physics) {
        return CustomScrollView(
          physics: physics,
          slivers: [
            SliverList(
              delegate: SliverChildBuilderDelegate((context, index) {
                return MangaSeriesItem(data: mangaSeries[index]);
              }, childCount: mangaSeries.length),
            ),
          ],
        );
      },
    );
  }
}

class MangaSeriesItem extends StatelessWidget {
  final MangaSeriesModel data;
  const MangaSeriesItem({super.key, required this.data});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () {
        Leader.push(
          context,
          IllustSeriesPage(id: data.id),
          icon: const Icon(FluentIcons.library),
          title: Text(data.title),
        );
      },
      behavior: HitTestBehavior.opaque,
      child: Column(
        children: [
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(width: 16),
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  constraints: const BoxConstraints(minHeight: 120),
                  child: Stack(
                    children: [
                      PixivImage(
                        data.url ?? '',
                        width: 120,
                        fit: BoxFit.fitWidth,
                      ),
                      Positioned(
                        top: 0,
                        right: 0,
                        child: Container(
                          margin: const EdgeInsets.only(top: 4, right: 4),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 4,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.3),
                            borderRadius: const BorderRadius.all(
                              Radius.circular(12),
                            ),
                          ),
                          child: Text(
                            '${data.publishedContentCount}',
                            style: FluentTheme.of(context).typography.caption
                                ?.copyWith(color: Colors.white),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      data.title,
                      style: FluentTheme.of(context).typography.bodyStrong,
                    ),
                    Text(
                      data.user?.name ?? '',
                      style: FluentTheme.of(context).typography.body,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      data.lastPublishedContentDatetime?.toShortTime() ?? '',
                      style: FluentTheme.of(context).typography.caption,
                    ),
                    const SizedBox(height: 8),
                    FilledButton(
                      onPressed: () {
                        Leader.push(
                          context,
                          IllustLightingPage(id: data.latestContentId),
                          icon: const Icon(FluentIcons.picture),
                          title: Text(data.title),
                        );
                      },
                      child: Text(I18n.of(context).view_latest),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 16),
            ],
          ),
          const SizedBox(height: 12),
          const Divider(),
        ],
      ),
    );
  }
}
