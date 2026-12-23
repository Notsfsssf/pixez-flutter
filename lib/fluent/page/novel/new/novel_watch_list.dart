import 'package:easy_refresh/easy_refresh.dart';
import 'package:fluent_ui/fluent_ui.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:pixez/component/pixez_default_header.dart';
import 'package:pixez/er/leader.dart';
import 'package:pixez/exts.dart';
import 'package:pixez/fluent/component/pixiv_image.dart';
import 'package:pixez/fluent/page/novel/series/novel_series_page.dart';
import 'package:pixez/fluent/page/novel/viewer/novel_viewer.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/models/novel_watch_list_model.dart';
import 'package:pixez/page/novel/new/novel_watch_list_notifier.dart';

class NovelWatchList extends StatefulHookConsumerWidget {
  const NovelWatchList({super.key});

  @override
  ConsumerState<ConsumerStatefulWidget> createState() => _State();
}

class _State extends ConsumerState<NovelWatchList> {
  @override
  Widget build(BuildContext context) {
    final controller = ref
        .watch(novelWatchListStoreProvider.notifier)
        .controller;
    final series = ref.watch(
      novelWatchListStoreProvider.select((e) => e.series),
    );
    useEffect(() {
      Future.delayed(Duration.zero, () {
        ref.read(novelWatchListStoreProvider.notifier).fetch();
      });
      return null;
    }, []);
    return EasyRefresh.builder(
      controller: controller,
      header: PixezDefault.header(context),
      footer: PixezDefault.footer(context),
      onRefresh: () async {
        ref.read(novelWatchListStoreProvider.notifier).fetch();
      },
      onLoad: () async {
        ref.read(novelWatchListStoreProvider.notifier).loadMore();
      },
      childBuilder: (context, physics) {
        return CustomScrollView(
          physics: physics,
          slivers: [
            SliverList(
              delegate: SliverChildBuilderDelegate((context, index) {
                return NovelSeriesItem(data: series[index]);
              }, childCount: series.length),
            ),
          ],
        );
      },
    );
  }
}

class NovelSeriesItem extends StatelessWidget {
  final NovelSeriesModel data;
  const NovelSeriesItem({super.key, required this.data});

  @override
  Widget build(BuildContext context) {
    final theme = FluentTheme.of(context);
    return GestureDetector(
      onTap: () {
        Leader.push(
          context,
          NovelSeriesPage(data.id),
          icon: const Icon(FluentIcons.reading_mode),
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
                            style: theme.typography.caption?.copyWith(
                              color: Colors.white,
                            ),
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
                    Text(data.title, style: theme.typography.subtitle),
                    Row(
                      children: [
                        Text(
                          data.user?.name ?? '',
                          style: theme.typography.bodyStrong,
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      data.lastPublishedContentDatetime.toShortTime(),
                      style: theme.typography.caption,
                    ),
                    const SizedBox(height: 8),
                    FilledButton(
                      onPressed: () {
                        Leader.push(
                          context,
                          NovelViewerPage(id: data.latestContentId),
                          icon: const Icon(FluentIcons.reading_mode),
                          title: Text(data.title),
                        );
                      },
                      child: Text(I18n.of(context).view_latest),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const Divider(),
        ],
      ),
    );
  }
}
