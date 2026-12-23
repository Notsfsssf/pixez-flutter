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
import 'package:material_ui/material_ui.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:pixez/component/pixez_default_header.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/page/user/bookmark/tag/bookmark_tag_store.dart';
import 'package:pixez/store/account_store.dart';
import 'package:pixez/utils/haptic_util.dart';

class UserBookmarkTagPage extends ConsumerStatefulWidget {
  final String? currentTag;

  const UserBookmarkTagPage({Key? key, this.currentTag}) : super(key: key);

  @override
  ConsumerState<UserBookmarkTagPage> createState() =>
      _UserBookmarkTagPageState();
}

class _UserBookmarkTagPageState extends ConsumerState<UserBookmarkTagPage>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  late String? currentTag;
  late TextEditingController _tagController;
  String? _suggestedTag;
  late int _userId;

  String get _currentRestrict =>
      _tabController.index == 0 ? 'public' : 'private';

  @override
  void initState() {
    _tabController = TabController(length: 2, vsync: this);
    currentTag = widget.currentTag;
    _tagController = TextEditingController(text: currentTag);
    _userId = int.parse(ref.read(accountStoreProvider).now!.userId);
    super.initState();
  }

  @override
  void dispose() {
    _tabController.dispose();
    _tagController.dispose();
    super.dispose();
  }

  void _chooseTag(String tag) {
    Navigator.of(context).pop({'tag': tag, 'restrict': _currentRestrict});
  }

  @override
  Widget build(BuildContext context) {
    final bookmarkTags = ref
        .watch(bookMarkTagStoreProvider(_userId, _currentRestrict))
        .bookmarkTags;
    return Scaffold(
      appBar: AppBar(title: _buildTabBar(context), elevation: 0.0),
      body: Column(
        children: [
          Container(
            height: 50,
            margin: EdgeInsets.symmetric(horizontal: 14.0, vertical: 8.0),
            child: Row(
              children: [
                Expanded(
                  child: Container(
                    decoration: BoxDecoration(
                      border: Border.all(
                        color: Theme.of(context).textTheme.bodyLarge!.color!
                            .withValues(alpha: 0.4),
                      ),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Container(
                            padding: EdgeInsets.symmetric(horizontal: 16.0),
                            child: TextField(
                              controller: _tagController,
                              decoration: InputDecoration(
                                border: InputBorder.none,
                                hintText: 'Enter tag name',
                              ),
                              onSubmitted: (v) {
                                Navigator.of(
                                  context,
                                ).pop({'tag': v, 'restrict': _currentRestrict});
                              },
                              onChanged: (v) {
                                setState(() {
                                  _suggestedTag = v;
                                });
                              },
                            ),
                          ),
                        ),

                        if (_suggestedTag != null && _suggestedTag!.isNotEmpty)
                          IconButton(
                            onPressed: () {
                              setState(() {
                                _suggestedTag = null;
                                _tagController.clear();
                              });
                            },
                            icon: Icon(Icons.clear),
                          ),
                        IconButton(
                          icon: Icon(Icons.check),
                          onPressed: () {
                            final text = _tagController.text.trim();
                            if (text.isEmpty) {
                              return;
                            }

                            Navigator.of(
                              context,
                            ).pop({'tag': text, 'restrict': _currentRestrict});
                          },
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          Builder(
            builder: (context) {
              final query = _tagController.text.trim().toLowerCase();
              final suggestions = bookmarkTags
                  .where((tag) => tag.name.toLowerCase().contains(query))
                  .take(8)
                  .toList();
              if (query.isEmpty || suggestions.isEmpty) {
                return const SizedBox.shrink();
              }
              return SizedBox(
                height: suggestions.length * 48.0,
                child: ListView(
                  shrinkWrap: true,
                  children: [
                    for (final tag in suggestions)
                      ListTile(
                        dense: true,
                        title: Text(tag.name),
                        trailing: Text(tag.count.toString()),
                        onTap: () => _chooseTag(tag.name),
                      ),
                  ],
                ),
              );
            },
          ),
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                NewWidget(restrict: "public"),
                NewWidget(restrict: "private"),
              ],
            ),
          ),
        ],
      ),
    );
  }

  TabBar _buildTabBar(BuildContext context) {
    return TabBar(
      onTap: (i) {
        HapticUtil.selectionClick();
        setState(() {});
      },
      controller: _tabController,
      tabs: <Widget>[
        Tab(text: I18n.of(context).public),
        Tab(text: I18n.of(context).private),
      ],
    );
  }
}

class NewWidget extends ConsumerStatefulWidget {
  final String restrict;

  const NewWidget({Key? key, required this.restrict}) : super(key: key);

  @override
  ConsumerState<NewWidget> createState() => _NewWidgetState();
}

class _NewWidgetState extends ConsumerState<NewWidget> {
  late final EasyRefreshController _refreshController;
  late int _userId;

  @override
  void initState() {
    _refreshController = EasyRefreshController(
      controlFinishLoad: true,
      controlFinishRefresh: true,
    );
    _userId = int.parse(ref.read(accountStoreProvider).now!.userId);
    super.initState();
    final notifier = ref.read(
      bookMarkTagStoreProvider(_userId, widget.restrict).notifier,
    );
    notifier.controller = _refreshController;
    Future.microtask(
      () => ref
          .read(bookMarkTagStoreProvider(_userId, widget.restrict).notifier)
          .fetch(),
    );
  }

  @override
  void dispose() {
    _refreshController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bookmarkTags = ref
        .watch(bookMarkTagStoreProvider(_userId, widget.restrict))
        .bookmarkTags;
    return EasyRefresh(
      controller: _refreshController,
      refreshOnStart: true,
      header: PixezDefault.header(context),
      footer: PixezDefault.footer(context),
      child: ListView(
        children: [
          ListTile(
            title: Text(I18n.of(context).all),
            onTap: () {
              Navigator.pop(context, {
                "tag": null,
                "restrict": widget.restrict,
              });
            },
          ),
          ListTile(
            title: Text(I18n.of(context).unclassified),
            onTap: () {
              Navigator.pop(context, {
                "tag": "未分類",
                "restrict": widget.restrict,
              }); //日语
            },
          ),
          for (var bookmarkTag in bookmarkTags)
            ListTile(
              title: Text(bookmarkTag.name),
              trailing: Text(bookmarkTag.count.toString()),
              onTap: () {
                Navigator.pop(context, {
                  "tag": bookmarkTag.name,
                  "restrict": widget.restrict,
                });
              },
            ),
        ],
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
