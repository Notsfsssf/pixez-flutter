/*
 * Copyright (C) 2020. by perol_notsf, All rights reserved
 *
 * This program is free software: you can redistribute it and/or modify it under
 * the terms of the GNU General Public License as published by the Free Software
 * Foundation, either version 3 of the License, or (at your option) any later version.
 *
 *  This program is distributed in the hope that it will be useful, but WITHOUT ANY
 *  WARRANTY; without even the implied warranty of MERCHANTABILITY or FITNESS
 *  FOR A PARTICULAR PURPOSE.  See the GNU General Public License for more details.
 *
 *  You should have received a copy of the GNU General Public License along with
 *  this program. If not, see <http://www.gnu.org/licenses/>.
 */
import 'package:fluent_ui/fluent_ui.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:pixez/er/leader.dart';
import 'package:pixez/fluent/page/novel/viewer/novel_viewer.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/page/novel/history/novel_history_store.dart';

class NovelHistory extends ConsumerStatefulWidget {
  @override
  _NovelHistoryState createState() => _NovelHistoryState();
}

class _NovelHistoryState extends ConsumerState<NovelHistory> {
  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      ref.read(novelHistoryStoreProvider.notifier).fetch();
    });
  }

  Future<void> _confirmDeleteAll(BuildContext context) async {
    final result = await showDialog(
      context: context,
      builder: (context) {
        return ContentDialog(
          title: Text("${I18n.of(context).delete} ${I18n.of(context).all}?"),
          actions: <Widget>[
            Button(
              child: Text(I18n.of(context).cancel),
              onPressed: () => Navigator.of(context).pop(),
            ),
            FilledButton(
              child: Text(I18n.of(context).ok),
              onPressed: () => Navigator.of(context).pop("OK"),
            ),
          ],
        );
      },
    );
    if (result == "OK") {
      ref.read(novelHistoryStoreProvider.notifier).deleteAll();
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(novelHistoryStoreProvider);
    return ScaffoldPage(
      header: PageHeader(
        title: Text(I18n.of(context).history),
        commandBar: CommandBar(
          mainAxisAlignment: MainAxisAlignment.end,
          primaryItems: [
            CommandBarButton(
              icon: const Icon(FluentIcons.delete),
              label: Text(I18n.of(context).delete),
              onPressed: () => _confirmDeleteAll(context),
            ),
          ],
        ),
      ),
      content: state.data.isNotEmpty
          ? ListView.builder(
              itemBuilder: (context, index) {
                final novel = state.data[index];
                return ListTile(
                  title: Text(novel.title),
                  subtitle: Text(novel.userName),
                  onPressed: () {
                    Leader.push(
                      context,
                      NovelViewerPage(id: novel.novelId),
                      icon: const Icon(FluentIcons.reading_mode),
                      title: Text(novel.title),
                    );
                  },
                  trailing: IconButton(
                    icon: const Icon(FluentIcons.delete),
                    onPressed: () {
                      ref
                          .read(novelHistoryStoreProvider.notifier)
                          .delete(novel.novelId);
                    },
                  ),
                );
              },
              itemCount: state.data.length,
            )
          : const SizedBox.shrink(),
    );
  }
}
