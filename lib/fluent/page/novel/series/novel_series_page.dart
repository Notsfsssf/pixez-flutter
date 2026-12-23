import 'package:easy_refresh/easy_refresh.dart';
import 'package:fluent_ui/fluent_ui.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:pixez/er/leader.dart';
import 'package:pixez/fluent/component/painter_avatar.dart';
import 'package:pixez/fluent/component/pixiv_image.dart';
import 'package:pixez/fluent/page/novel/component/novel_bookmark_button.dart';
import 'package:pixez/fluent/page/novel/user/novel_users_page.dart';
import 'package:pixez/fluent/page/novel/viewer/novel_viewer.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/models/novel_recom_response.dart';
import 'package:pixez/models/novel_series_detail.dart';
import 'package:pixez/network/api_client.dart';
import 'package:pixez/page/novel/new/novel_watch_list_notifier.dart';
import 'package:share_plus/share_plus.dart';

final novelSeriesProvider =
    NotifierProvider<NovelSeriesNotifier, NovelSeriesState?>(() {
      return NovelSeriesNotifier();
    });

class NovelSeriesState {
  final NovelSeriesDetail novelSeriesDetail;
  final List<Novel> novels;
  final String? nextUrl;

  NovelSeriesState(this.novelSeriesDetail, this.novels, this.nextUrl);
}

class NovelSeriesNotifier extends Notifier<NovelSeriesState?> {
  final EasyRefreshController refreshController = EasyRefreshController(
    controlFinishLoad: true,
    controlFinishRefresh: true,
  );

  Future<void> fetch(int id) async {
    try {
      final response = await apiClient.novelSeries(id);
      final detail = NovelSeriesResponse.fromJson(response.data);
      final result = NovelSeriesState(
        detail.novelSeriesDetail,
        detail.novels,
        detail.nextUrl,
      );
      state = result;
      refreshController.finishRefresh();
    } catch (e) {
      print(e);
      refreshController.finishRefresh(IndicatorResult.fail);
    }
  }

  Future<void> onLoadNext() async {
    if (state?.nextUrl != null) {
      try {
        final response = await apiClient.getNext(state!.nextUrl!);
        final detail = NovelSeriesResponse.fromJson(response.data);
        final result = NovelSeriesState(
          detail.novelSeriesDetail,
          state!.novels + detail.novels,
          detail.nextUrl,
        );
        state = result;
        refreshController.finishLoad(
          IndicatorResult.success,
          detail.nextUrl == null,
        );
      } catch (e) {
        print(e);
        refreshController.finishLoad(IndicatorResult.fail);
      }
    } else {
      refreshController.finishLoad(IndicatorResult.success, true);
    }
  }

  Future<void> addWatchlist() async {
    try {
      await apiClient.watchListNovelAdd(state!.novelSeriesDetail.id.toString());
      final updatedDetail = state!.novelSeriesDetail;
      updatedDetail.watchlistAdded = true;
      final result = NovelSeriesState(
        updatedDetail,
        state!.novels,
        state!.nextUrl,
      );
      state = result;
    } catch (e) {
      print(e);
    }
  }

  Future<void> removeWatchlist() async {
    try {
      await apiClient.watchListNovelDelete(
        state!.novelSeriesDetail.id.toString(),
      );
      final updatedDetail = state!.novelSeriesDetail;
      updatedDetail.watchlistAdded = false;
      final result = NovelSeriesState(
        updatedDetail,
        state!.novels,
        state!.nextUrl,
      );
      state = result;
    } catch (e) {
      print(e);
    }
  }

  @override
  NovelSeriesState? build() {
    return null;
  }
}

class NovelSeriesPage extends HookConsumerWidget {
  final int id;
  const NovelSeriesPage(this.id, {Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(novelSeriesProvider);
    final refreshState = useState(0);
    final theme = FluentTheme.of(context);
    return ScaffoldPage(
      header: PageHeader(
        title: Row(
          children: [
            if (data != null) ...[
              PainterAvatar(
                url: data.novelSeriesDetail.user.profileImageUrls.medium,
                id: data.novelSeriesDetail.user.id,
                size: const Size(30, 30),
                onTap: () {
                  Leader.push(
                    context,
                    NovelUsersPage(id: data.novelSeriesDetail.user.id),
                    icon: const Icon(FluentIcons.contact),
                    title: Text(data.novelSeriesDetail.user.name),
                  );
                },
              ),
              Padding(
                padding: const EdgeInsets.only(left: 8.0),
                child: Text(
                  "${data.novelSeriesDetail.user.name}",
                  style: theme.typography.bodyStrong,
                ),
              ),
            ],
          ],
        ),
        commandBar: CommandBar(
          mainAxisAlignment: MainAxisAlignment.end,
          primaryItems: [
            CommandBarButton(
              icon: const Icon(FluentIcons.share),
              onPressed: () {
                final box = context.findRenderObject() as RenderBox?;
                final pos = box != null
                    ? box.localToGlobal(Offset.zero) & box.size
                    : null;
                final link = "https://www.pixiv.net/novel/series/$id";
                SharePlus.instance.share(
                  ShareParams(text: link, sharePositionOrigin: pos),
                );
              },
            ),
          ],
        ),
      ),
      content: EasyRefresh(
        refreshOnStart: true,
        controller: ref.read(novelSeriesProvider.notifier).refreshController,
        onLoad: () async {
          await ref.read(novelSeriesProvider.notifier).onLoadNext();
        },
        onRefresh: () async {
          await ref.read(novelSeriesProvider.notifier).fetch(id);
        },
        child: Builder(
          builder: (context) {
            if (data != null) {
              return CustomScrollView(
                slivers: [
                  SliverToBoxAdapter(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        const SizedBox(height: 24),
                        SelectionArea(
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16.0,
                            ),
                            child: Text(
                              "${data.novelSeriesDetail.title}",
                              style: theme.typography.subtitle,
                            ),
                          ),
                        ),
                        SelectionArea(
                          child: Padding(
                            padding: const EdgeInsets.all(16.0),
                            child: Text(
                              "${data.novelSeriesDetail.caption ?? ""}",
                              style: theme.typography.caption,
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        if (data.novelSeriesDetail.watchlistAdded == true)
                          Button(
                            onPressed: () {
                              ref
                                  .read(novelSeriesProvider.notifier)
                                  .removeWatchlist();
                              ref
                                  .read(novelWatchListStoreProvider.notifier)
                                  .fetch();
                            },
                            child: Text(I18n.of(context).watchlist_added),
                          )
                        else
                          FilledButton(
                            onPressed: () {
                              ref
                                  .read(novelSeriesProvider.notifier)
                                  .addWatchlist();
                              ref
                                  .read(novelWatchListStoreProvider.notifier)
                                  .fetch();
                            },
                            child: Text(I18n.of(context).add_to_watchlist),
                          ),
                        const SizedBox(height: 12),
                      ],
                    ),
                  ),
                  SliverToBoxAdapter(
                    child: Column(
                      children: [
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16.0),
                          child: SizedBox(
                            width: double.infinity,
                            child: FilledButton(
                              onPressed: () {
                                Leader.push(
                                  context,
                                  NovelViewerPage(id: data.novels.last.id),
                                  icon: const Icon(FluentIcons.reading_mode),
                                  title: Text(data.novels.last.title),
                                );
                              },
                              child: Text(I18n.of(context).view_the_latest),
                            ),
                          ),
                        ),
                        const Divider(),
                      ],
                    ),
                  ),
                  SliverList(
                    delegate: SliverChildBuilderDelegate((context, index) {
                      final novel = data.novels[index];
                      return _buildItem(context, novel, index, refreshState);
                    }, childCount: data.novels.length),
                  ),
                ],
              );
            }
            return const CustomScrollView(slivers: []);
          },
        ),
      ),
    );
  }

  Widget _buildItem(
    BuildContext context,
    Novel novel,
    int index,
    ValueNotifier<int> refreshState,
  ) {
    final theme = FluentTheme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 4.0),
      child: Card(
        padding: EdgeInsets.zero,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () async {
            await Navigator.of(context, rootNavigator: true).push(
              FluentPageRoute(
                builder: (BuildContext context) =>
                    NovelViewerPage(id: novel.id, novel: novel),
              ),
            );
            refreshState.value = refreshState.value + 1;
          },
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
                      padding: const EdgeInsets.all(8.0),
                      child: PixivImage(novel.imageUrls.medium, width: 80),
                    ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Padding(
                            padding: const EdgeInsets.only(top: 8.0, left: 8.0),
                            child: Text(
                              "#${index + 1} ${novel.title}",
                              overflow: TextOverflow.ellipsis,
                              style: theme.typography.body,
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
                              style: theme.typography.caption!.copyWith(
                                color: theme.accentColor,
                              ),
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8.0,
                            ),
                            child: Wrap(
                              crossAxisAlignment: WrapCrossAlignment.center,
                              spacing: 4,
                              runSpacing: 2,
                              children: [
                                for (var f in novel.tags)
                                  Text(f.name, style: theme.typography.caption),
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
        ),
      ),
    );
  }
}
