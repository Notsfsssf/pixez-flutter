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

import 'package:dio/dio.dart';
import 'package:fluent_ui/fluent_ui.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:pixez/er/leader.dart';
import 'package:pixez/er/lprinter.dart';
import 'package:pixez/fluent/component/context_menu.dart';
import 'package:pixez/fluent/component/pixiv_image.dart';
import 'package:pixez/fluent/page/novel/search/novel_result_page.dart';
import 'package:pixez/fluent/page/novel/series/novel_series_page.dart';
import 'package:pixez/fluent/page/novel/user/novel_users_page.dart';
import 'package:pixez/fluent/page/novel/viewer/novel_viewer.dart';
import 'package:pixez/fluent/page/picture/illust_lighting_page.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/models/tags.dart';
import 'package:pixez/models/trend_tags.dart';
import 'package:pixez/network/api_client.dart';
import 'package:pixez/store/tag_history_store.dart';

class NovelSearchPage extends ConsumerStatefulWidget {
  final String? initialQuery;

  const NovelSearchPage({Key? key, this.initialQuery}) : super(key: key);

  @override
  ConsumerState<NovelSearchPage> createState() => _NovelSearchPageState();
}

class _NovelSearchPageState extends ConsumerState<NovelSearchPage> {
  late TextEditingController _textEditingController;
  List<TrendTags> _tags = [];
  int? _id;

  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      ref.read(tagHistoryStoreProvider.notifier).fetch();
    });
    _textEditingController = TextEditingController(
      text: widget.initialQuery ?? '',
    );
    fetch();
  }

  Future<void> fetch() async {
    try {
      Response response = await apiClient.getNovelTrendTags();
      TrendingTag trendingTag = TrendingTag.fromJson(response.data);
      if (mounted) {
        setState(() {
          _tags = trendingTag.trend_tags;
        });
      }
    } catch (e) {
      LPrinter.d(e);
    }
  }

  @override
  void dispose() {
    _textEditingController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tagHistory = ref.watch(tagHistoryStoreProvider);
    final theme = FluentTheme.of(context);
    final novelHistory = tagHistory.tags
        .where((element) => element.type == 1)
        .toList();

    return ScaffoldPage(
      padding: EdgeInsets.zero,
      header: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
        child: Row(
          children: [
            Expanded(
              child: TextBox(
                controller: _textEditingController,
                placeholder: I18n.of(context).search,
                onChanged: (v) {
                  setState(() {
                    _id = int.tryParse(v);
                  });
                },
                onSubmitted: (v) {
                  final value = v.trim();
                  if (value.isEmpty) return;
                  Leader.push(context, NovelResultPage(word: value));
                },
              ),
            ),
            const SizedBox(width: 8),
            IconButton(
              icon: const Icon(FluentIcons.search),
              onPressed: () {
                final value = _textEditingController.text.trim();
                if (value.isNotEmpty) {
                  Leader.push(context, NovelResultPage(word: value));
                }
              },
            ),
          ],
        ),
      ),
      content: CustomScrollView(
        slivers: [
          if (_id != null)
            SliverList(
              delegate: SliverChildListDelegate([
                ListTile(
                  title: Text("$_id"),
                  subtitle: const Text("Novel Id"),
                  onPressed: () {
                    Leader.push(context, NovelViewerPage(id: _id!));
                  },
                ),
                const Divider(),
                ListTile(
                  title: Text("$_id"),
                  subtitle: const Text("Series Id"),
                  onPressed: () {
                    Leader.push(context, NovelSeriesPage(_id!));
                  },
                ),
                const Divider(),
                ListTile(
                  title: Text("$_id"),
                  subtitle: const Text("Author Id"),
                  onPressed: () {
                    Leader.push(context, NovelUsersPage(id: _id!));
                  },
                ),
              ]),
            ),
          if (novelHistory.isNotEmpty) ...[
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16.0,
                  vertical: 4.0,
                ),
                child: Wrap(
                  spacing: 6.0,
                  runSpacing: 6.0,
                  children: [
                    for (var f in novelHistory) _buildHistoryChip(f, context),
                  ],
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: Center(
                child: HyperlinkButton(
                  onPressed: () {
                    ref.read(tagHistoryStoreProvider.notifier).deleteAll();
                  },
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(FluentIcons.delete, size: 14.0),
                      const SizedBox(width: 4.0),
                      Text(I18n.of(context).clear_search_tag_history),
                    ],
                  ),
                ),
              ),
            ),
          ],
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: 16.0,
                vertical: 8.0,
              ),
              child: Text(
                I18n.of(context).recommand_tag,
                style: theme.typography.subtitle,
              ),
            ),
          ),
          if (_tags.isNotEmpty)
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 16.0),
              sliver: SliverGrid(
                delegate: SliverChildBuilderDelegate((context, index) {
                  return _buildTagItem(context, _tags[index]);
                }, childCount: _tags.length),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 3,
                  mainAxisSpacing: 4.0,
                  crossAxisSpacing: 4.0,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildTagItem(BuildContext context, TrendTags tag) {
    return ContextMenu(
      items: [
        MenuFlyoutItem(
          leading: const Icon(FluentIcons.picture),
          text: Text(I18n.of(context).illust),
          onPressed: () {
            Leader.push(context, IllustLightingPage(id: tag.illust.id));
          },
        ),
      ],
      child: HoverButton(
        onPressed: () {
          Leader.push(context, NovelResultPage(word: tag.tag));
        },
        builder: (context, states) {
          return ClipRRect(
            borderRadius: BorderRadius.circular(4.0),
            child: Stack(
              fit: StackFit.expand,
              children: [
                PixivImage(
                  tag.illust.imageUrls.squareMedium,
                  fit: BoxFit.cover,
                ),
                Container(color: Colors.black.withValues(alpha: 0.3)),
                Align(
                  alignment: Alignment.bottomCenter,
                  child: Padding(
                    padding: const EdgeInsets.all(4.0),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          "#${tag.tag}",
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 14,
                          ),
                          textAlign: TextAlign.center,
                        ),
                        if (tag.translatedName != null &&
                            tag.translatedName!.isNotEmpty)
                          Text(
                            tag.translatedName!,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                            ),
                            textAlign: TextAlign.center,
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildHistoryChip(TagsPersist f, BuildContext context) {
    return ContextMenu(
      items: [
        MenuFlyoutItem(
          leading: const Icon(FluentIcons.delete),
          text: Text(I18n.of(context).delete),
          onPressed: () {
            ref.read(tagHistoryStoreProvider.notifier).delete(f.id!);
          },
        ),
      ],
      child: Button(
        onPressed: () {
          Navigator.of(context, rootNavigator: true).push(
            FluentPageRoute(
              builder: (context) => NovelResultPage(
                word: f.name,
                translatedName: f.translatedName,
              ),
            ),
          );
        },
        child: Text(f.name, style: const TextStyle(fontSize: 12.0)),
      ),
    );
  }
}
