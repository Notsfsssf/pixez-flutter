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

import 'package:fluent_ui/fluent_ui.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:pixez/er/leader.dart';
import 'package:pixez/fluent/component/context_menu.dart';
import 'package:pixez/fluent/component/pixez_button.dart';
import 'package:pixez/fluent/page/picture/illust_lighting_page.dart';
import 'package:pixez/fluent/page/user/users_page.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/models/browsing_history.dart';
import 'package:pixez/page/history/history_store.dart';
import 'package:pixez/page/history/history_timeline.dart';

class HistoryPage extends HookConsumerWidget {
  const HistoryPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final controller = useTextEditingController();
    final word = useValueListenable(controller).text.trim();
    final imageMode = ref.watch(historyImageModeProvider);
    return ScaffoldPage(
      header: PageHeader(
        title: Text(I18n.of(context).history),
        commandBar: Row(
          spacing: 8,
          children: [
            Expanded(
              child: TextBox(
                controller: controller,
                placeholder: I18n.of(context).search_word_hint,
                prefix: IconButton(
                  icon: Icon(FluentIcons.delete),
                  onPressed: () async => await _confirmDelete(context, ref),
                ),
                suffix: IconButton(
                  icon: Icon(FluentIcons.clear),
                  onPressed: controller.clear,
                ),
              ),
            ),
            Tooltip(
              message: I18n.of(context).layout_mode,
              child: IconButton(
                icon: Icon(
                  imageMode ? FluentIcons.list : WindowsIcons.grid_view,
                ),
                onPressed: ref.read(historyImageModeProvider.notifier).toggle,
              ),
            ),
          ],
        ),
      ),
      content: HistoryTimeline(
        word: word,
        imageMode: imageMode,
        itemBuilder: (context, entry, child) {
          void open() => Leader.push(
            context,
            entry.isArtist
                ? UsersPage(id: entry.targetId)
                : IllustLightingPage(id: entry.targetId),
            icon: Icon(
              entry.isArtist ? FluentIcons.contact : FluentIcons.picture,
            ),
            title: Text(entry.displayName),
          );
          return ContextMenu(
            items: [
              MenuFlyoutItem(
                text: const Text('Open'),
                leading: const Icon(WindowsIcons.open_in_new_window),
                onPressed: open,
              ),
              MenuFlyoutItem(
                text: Text(I18n.of(context).delete),
                leading: const Icon(FluentIcons.delete),
                onPressed: () => _confirmDelete(context, ref, entry),
              ),
            ],
            child: PixEzButton(noPadding: true, onPressed: open, child: child),
          );
        },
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
        return ContentDialog(
          title: Text(
            "${I18n.of(context).delete} ${entry?.displayName ?? I18n.of(context).all}?",
          ),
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
