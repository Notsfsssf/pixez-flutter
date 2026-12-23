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
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:pixez/er/leader.dart';
import 'package:pixez/fluent/component/painter_avatar.dart';
import 'package:pixez/fluent/page/follow/follow_list.dart';
import 'package:pixez/fluent/page/novel/bookmark/novel_bookmark_page.dart';
import 'package:pixez/fluent/page/novel/new/novel_new_list.dart';
import 'package:pixez/fluent/page/novel/new/novel_watch_list.dart';
import 'package:pixez/fluent/page/novel/user/novel_users_page.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/store/account_store.dart';

class NovelNewPage extends ConsumerStatefulWidget {
  @override
  _NovelNewPageState createState() => _NovelNewPageState();
}

class _NovelNewPageState extends ConsumerState<NovelNewPage>
    with AutomaticKeepAliveClientMixin {
  int _selectedIndex = 0;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final account = ref.watch(accountStoreProvider).now;
    return NavigationView(
      pane: NavigationPane(
        displayMode: PaneDisplayMode.top,
        selected: _selectedIndex,
        onChanged: (index) {
          setState(() => _selectedIndex = index);
        },
        items: [
          PaneItem(
            icon: const Icon(FluentIcons.news),
            title: Text(I18n.of(context).news),
            body: const NovelNewList(),
          ),
          PaneItem(
            icon: const Icon(FluentIcons.bookmarks),
            title: Text(I18n.of(context).bookmark),
            body: NovelBookmarkPage(),
          ),
          PaneItem(
            icon: const Icon(FluentIcons.reading_mode),
            title: Text(I18n.of(context).watchlist),
            body: (account != null) ? const NovelWatchList() : Container(),
          ),
          PaneItem(
            icon: const Icon(FluentIcons.follow_user),
            title: Text(I18n.of(context).follow),
            body: (account != null)
                ? FollowList(id: int.parse(account.userId), isNovel: true)
                : Container(),
          ),
        ],
        footerItems: [
          if (account != null)
            PaneItemWidgetAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12.0),
                child: SizedBox(
                  height: 26,
                  width: 26,
                  child: PainterAvatar(
                    url: account.userImage,
                    id: int.parse(account.userId),
                    onTap: () {
                      Leader.push(
                        context,
                        NovelUsersPage(id: int.parse(account.userId)),
                        icon: const Icon(FluentIcons.account_management),
                        title: Text(I18n.of(context).my),
                      );
                    },
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  @override
  bool get wantKeepAlive => true;
}
