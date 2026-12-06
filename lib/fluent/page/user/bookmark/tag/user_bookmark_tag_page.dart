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

import 'package:easy_refresh/easy_refresh.dart';
import 'package:fluent_ui/fluent_ui.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/page/user/bookmark/tag/bookmark_tag_store.dart';
import 'package:pixez/store/account_store.dart';

class UserBookmarkTagPage extends StatefulWidget {
  @override
  _UserBookmarkTagPageState createState() => _UserBookmarkTagPageState();
}

class _UserBookmarkTagPageState extends State<UserBookmarkTagPage> {
  @override
  Widget build(BuildContext context) {
    return ScaffoldPage(
      header: PageHeader(title: Text(I18n.of(context).tag)),
      content: NavigationView(
        pane: NavigationPane(
          items: [
            PaneItem(
              icon: Icon(FluentIcons.public_folder),
              title: Text(I18n.of(context).public),
              body: NewWidget(restrict: "public"),
            ),
            PaneItem(
              icon: Icon(FluentIcons.lock),
              title: Text(I18n.of(context).private),
              body: NewWidget(restrict: "private"),
            ),
          ],
          displayMode: PaneDisplayMode.top,
        ),
      ),
    );
  }
}

class NewWidget extends StatelessWidget {
  final String restrict;

  const NewWidget({Key? key, required this.restrict}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return _BookmarkTagList(restrict: restrict);
  }
}

class _BookmarkTagList extends ConsumerStatefulWidget {
  final String restrict;

  const _BookmarkTagList({required this.restrict});

  @override
  ConsumerState<_BookmarkTagList> createState() => _BookmarkTagListState();
}

class _BookmarkTagListState extends ConsumerState<_BookmarkTagList> {
  late final EasyRefreshController _easyRefreshController;
  late final TextEditingController _searchController;
  late int _userId;

  @override
  void initState() {
    super.initState();
    _easyRefreshController = EasyRefreshController(
      controlFinishLoad: true,
      controlFinishRefresh: true,
    );
    _userId = int.parse(ref.read(accountStoreProvider).now!.userId);
    _searchController = TextEditingController();
    final notifier = ref.read(
      bookMarkTagStoreProvider(_userId, widget.restrict).notifier,
    );
    notifier.controller = _easyRefreshController;
    Future.microtask(
      () => ref
          .read(bookMarkTagStoreProvider(_userId, widget.restrict).notifier)
          .fetch(),
    );
  }

  @override
  void dispose() {
    _easyRefreshController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bookmarkTags = ref
        .watch(bookMarkTagStoreProvider(_userId, widget.restrict))
        .bookmarkTags;
    final query = _searchController.text.trim().toLowerCase();
    final tags = bookmarkTags
        .where((tag) => query.isEmpty || tag.name.toLowerCase().contains(query))
        .toList();
    return EasyRefresh(
      controller: _easyRefreshController,
      refreshOnStart: false,
      child: ListView.builder(
        itemBuilder: (context, index) {
          if (index == 0)
            return Padding(
              padding: const EdgeInsets.all(12),
              child: TextBox(
                controller: _searchController,
                placeholder: I18n.of(context).tag,
                onChanged: (_) => setState(() {}),
              ),
            );
          else if (index == 1)
            return ListTile(
              title: Text(I18n.of(context).all),
              onPressed: () {
                Navigator.pop(context, {
                  "tag": null,
                  "restrict": widget.restrict,
                });
              },
            );
          else if (index == 2)
            return ListTile(
              title: Text(I18n.of(context).unclassified),
              onPressed: () {
                Navigator.pop(context, {
                  "tag": "未分類",
                  "restrict": widget.restrict,
                }); //日语
              },
            );
          var bookmarkTag = tags[index - 3];
          return ListTile(
            title: Text(bookmarkTag.name),
            trailing: Text(bookmarkTag.count.toString()),
            onPressed: () {
              Navigator.pop(context, {
                "tag": bookmarkTag.name,
                "restrict": widget.restrict,
              });
            },
          );
        },
        itemCount: tags.length + 3,
      ),
      onRefresh: () async {
        await ref
            .read(bookMarkTagStoreProvider(_userId, widget.restrict).notifier)
            .fetch();
      },
      onLoad: () async {
        await ref
            .read(bookMarkTagStoreProvider(_userId, widget.restrict).notifier)
            .next();
      },
    );
  }
}
