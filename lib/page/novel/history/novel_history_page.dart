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
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pixez/er/leader.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/page/novel/history/novel_history_store.dart';
import 'package:pixez/page/novel/viewer/novel_viewer.dart';
import 'package:pixez/utils/haptic_util.dart';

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

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(novelHistoryStoreProvider);
    return Scaffold(
      appBar: AppBar(title: Text(I18n.of(context).history)),
      floatingActionButton: FloatingActionButton(
        child: Icon(Icons.delete_forever),
        onPressed: () async {
          HapticUtil.selectionClick();
          final result = await showDialog(
            context: context,
            builder: (context) {
              return AlertDialog(
                title: Text(
                  "${I18n.of(context).delete} ${I18n.of(context).all}?",
                ),
                actions: <Widget>[
                  TextButton(
                    child: Text(I18n.of(context).cancel),
                    onPressed: () {
                      Navigator.of(context).pop();
                    },
                  ),
                  TextButton(
                    child: Text(I18n.of(context).ok),
                    onPressed: () {
                      Navigator.of(context).pop("OK");
                    },
                  ),
                ],
              );
            },
          );
          if (result == "OK") {
            ref.read(novelHistoryStoreProvider.notifier).deleteAll();
          }
        },
      ),
      body: state.data.isNotEmpty
          ? ListView.builder(
              itemBuilder: (context, index) {
                final novel = state.data[index];
                return ListTile(
                  title: Text(novel.title),
                  subtitle: Text(novel.userName),
                  onTap: () {
                    HapticUtil.selectionClick();
                    Leader.push(context, NovelViewerPage(id: novel.novelId));
                  },
                  trailing: IconButton(
                    icon: Icon(Icons.delete),
                    onPressed: () {
                      HapticUtil.selectionClick();
                      ref
                          .read(novelHistoryStoreProvider.notifier)
                          .delete(novel.novelId);
                    },
                  ),
                );
              },
              itemCount: state.data.length,
            )
          : Container(),
    );
  }
}
