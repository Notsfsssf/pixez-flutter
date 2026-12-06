import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/models/tags.dart';
import 'package:pixez/network/api_client.dart';
import 'package:pixez/page/novel/search/novel_result_list.dart';
import 'package:pixez/page/painter/painter_list.dart';
import 'package:pixez/store/tag_history_store.dart';
import 'package:pixez/utils/haptic_util.dart';

class NovelResultPage extends ConsumerStatefulWidget {
  final String word;
  final String? translatedName;

  const NovelResultPage({Key? key, required this.word, this.translatedName})
    : super(key: key);

  @override
  _NovelResultPageState createState() => _NovelResultPageState();
}

class _NovelResultPageState extends ConsumerState<NovelResultPage> {
  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      ref
          .read(tagHistoryStoreProvider.notifier)
          .insert(
            TagsPersist(
              name: widget.word,
              translatedName: widget.translatedName ?? "",
            ),
          );
    });
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: Text(widget.word),
          bottom: TabBar(
            onTap: (i) {
              HapticUtil.selectionClick();
            },
            tabs: [
              Tab(child: Text('Novel')),
              Tab(child: Text(I18n.of(context).painter)),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            NovelResultList(word: widget.word),
            PainterList(
              futureGet: () => apiClient.getSearchUser(widget.word),
              isNovel: true,
            ),
          ],
        ),
      ),
    );
  }
}
