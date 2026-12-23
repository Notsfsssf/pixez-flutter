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
import 'package:pixez/er/leader.dart';
import 'package:pixez/fluent/page/novel/bookmark/novel_bookmark_page.dart';
import 'package:pixez/fluent/page/novel/history/novel_history_page.dart';
import 'package:pixez/fluent/page/novel/new/novel_new_page.dart';
import 'package:pixez/fluent/page/novel/rank/novel_rank_page.dart';
import 'package:pixez/fluent/page/novel/recom/novel_recom_page.dart';
import 'package:pixez/fluent/page/novel/search/novel_search_page.dart';
import 'package:pixez/i18n.dart';

class NovelPage extends StatefulWidget {
  const NovelPage({super.key});

  @override
  State<NovelPage> createState() => _NovelPageState();
}

class _NovelPageState extends State<NovelPage> {
  int _selectedIndex = 0;

  Widget _buildNavButton(
    BuildContext context, {
    required int index,
    required IconData icon,
    required String label,
  }) {
    final isSelected = _selectedIndex == index;
    return Tooltip(
      message: label,
      child: isSelected
          ? FilledButton(
              onPressed: () => setState(() => _selectedIndex = index),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(icon, size: 16),
                  const SizedBox(width: 6),
                  Text(label),
                ],
              ),
            )
          : Button(
              onPressed: () => setState(() => _selectedIndex = index),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(icon, size: 16),
                  const SizedBox(width: 6),
                  Text(label),
                ],
              ),
            ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final i18n = I18n.of(context);
    return ScaffoldPage(
      padding: EdgeInsets.zero,
      header: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 12.0),
        child: Row(
          children: [
            Text(
              i18n.novel,
              style: FluentTheme.of(context).typography.subtitle,
            ),
            const SizedBox(width: 24),
            Expanded(
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _buildNavButton(
                    context,
                    index: 0,
                    icon: FluentIcons.home,
                    label: i18n.recommend,
                  ),
                  _buildNavButton(
                    context,
                    index: 1,
                    icon: FluentIcons.trophy,
                    label: i18n.rank,
                  ),
                  _buildNavButton(
                    context,
                    index: 2,
                    icon: FluentIcons.news,
                    label: i18n.news,
                  ),
                  _buildNavButton(
                    context,
                    index: 3,
                    icon: FluentIcons.bookmarks,
                    label: i18n.bookmark,
                  ),
                  _buildNavButton(
                    context,
                    index: 4,
                    icon: FluentIcons.history,
                    label: i18n.history,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Tooltip(
              message: i18n.search,
              child: IconButton(
                icon: const Icon(FluentIcons.search, size: 18),
                onPressed: () => Leader.push(
                  context,
                  NovelSearchPage(),
                  title: Text(i18n.search),
                  icon: const Icon(FluentIcons.search),
                ),
              ),
            ),
          ],
        ),
      ),
      content: IndexedStack(
        index: _selectedIndex,
        children: [
          NovelRecomPage(),
          NovelRankPage(),
          NovelNewPage(),
          NovelBookmarkPage(),
          NovelHistory(),
        ],
      ),
    );
  }
}
