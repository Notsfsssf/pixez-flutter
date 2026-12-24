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

import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/models/browsing_history.dart';
import 'package:pixez/page/history/history_store.dart';
import 'package:pixez/page/history/history_timeline.dart';
import 'package:pixez/page/picture/illust_lighting_page.dart';
import 'package:pixez/page/user/users_page.dart';
import 'package:pixez/utils/haptic_util.dart';

class HistoryPage extends HookConsumerWidget {
  const HistoryPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final controller = useTextEditingController();
    final word = useValueListenable(controller).text.trim();
    final imageMode = ref.watch(historyImageModeProvider);
    return Scaffold(
      appBar: AppBar(
        title: TextField(
          controller: controller,
          decoration: InputDecoration(
            border: InputBorder.none,
            hintText: I18n.of(context).search_word_hint,
          ),
        ),
        actions: <Widget>[
          IconButton(icon: Icon(Icons.close), onPressed: controller.clear),
          IconButton(
            tooltip: I18n.of(context).layout_mode,
            icon: Icon(imageMode ? Icons.view_list_outlined : Icons.grid_view),
            onPressed: ref.read(historyImageModeProvider.notifier).toggle,
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        child: Icon(Icons.delete),
        onPressed: () {
          _confirmDelete(context, ref);
        },
      ),
      body: HistoryTimeline(
        word: word,
        imageMode: imageMode,
        itemBuilder: (context, entry, child) => InkWell(
          onTap: () {
            HapticUtil.selectionClick();
            Navigator.of(context, rootNavigator: true).push(
              MaterialPageRoute(
                builder: (_) => entry.isArtist
                    ? UsersPage(id: entry.targetId)
                    : IllustLightingPage(id: entry.targetId),
              ),
            );
          },
          onLongPress: () {
            HapticUtil.heavy();
            _confirmDelete(context, ref, entry);
          },
          child: child,
        ),
      ),
    );
  }

  Future<void> _confirmDelete(
    BuildContext context,
    WidgetRef ref, [
    HistoryEntry? entry,
  ]) async {
    final result = await showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: Text(
            "${I18n.of(context).delete} ${entry?.displayName ?? I18n.of(context).all}?",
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
    if (result == "OK" && context.mounted) {
      final history = ref.read(historyProvider);
      if (entry == null) {
        await history.deleteAll();
      } else {
        await history.delete(entry);
      }
    }
  }
}
