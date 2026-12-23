import 'package:fluent_ui/fluent_ui.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:pixez/fluent/page/novel/search/novel_result_list.dart';
import 'package:pixez/fluent/page/painter/painter_list.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/models/tags.dart';
import 'package:pixez/network/api_client.dart';
import 'package:pixez/store/tag_history_store.dart';

class NovelResultPage extends ConsumerStatefulWidget {
  final String word;
  final String? translatedName;

  const NovelResultPage({Key? key, required this.word, this.translatedName})
    : super(key: key);

  @override
  ConsumerState<NovelResultPage> createState() => _NovelResultPageState();
}

class _NovelResultPageState extends ConsumerState<NovelResultPage> {
  int _tabIndex = 0;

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
    return ScaffoldPage(
      padding: EdgeInsets.zero,
      header: PageHeader(title: Text(widget.word)),
      content: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
            child: Row(
              children: [
                _tabIndex == 0
                    ? FilledButton(
                        onPressed: () => setState(() => _tabIndex = 0),
                        child: const Text('Novel'),
                      )
                    : Button(
                        onPressed: () => setState(() => _tabIndex = 0),
                        child: const Text('Novel'),
                      ),
                const SizedBox(width: 8),
                _tabIndex == 1
                    ? FilledButton(
                        onPressed: () => setState(() => _tabIndex = 1),
                        child: Text(I18n.of(context).painter),
                      )
                    : Button(
                        onPressed: () => setState(() => _tabIndex = 1),
                        child: Text(I18n.of(context).painter),
                      ),
              ],
            ),
          ),
          Expanded(
            child: IndexedStack(
              index: _tabIndex,
              children: [
                NovelResultList(word: widget.word),
                PainterList(
                  futureGet: () => apiClient.getSearchUser(widget.word),
                  isNovel: true,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
