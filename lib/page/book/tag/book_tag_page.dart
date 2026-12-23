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

import 'package:material_ui/material_ui.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/page/search/result_illust_list.dart';
import 'package:pixez/store/book_tag_store.dart';
import 'package:pixez/utils/haptic_util.dart';

class BookTagPage extends ConsumerStatefulWidget {
  @override
  ConsumerState<BookTagPage> createState() => _BookTagPageState();
}

class _BookTagPageState extends ConsumerState<BookTagPage>
    with TickerProviderStateMixin {
  bool edit = false;

  late TabController _tabController;

  @override
  void initState() {
    _tabController = TabController(
      length: ref.read(bookTagStoreProvider).bookTagList.length,
      vsync: this,
    );
    super.initState();
  }

  @override
  void dispose() {
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bookTagList = ref.watch(
      bookTagStoreProvider.select((state) => state.bookTagList),
    );
    if (edit) {
      return Container(
        child: Column(
          children: [
            AppBar(
              elevation: 0.0,
              backgroundColor: Colors.transparent,
              actions: [
                IconButton(
                  icon: Icon(Icons.save),
                  onPressed: () {
                    setState(() {
                      edit = false;
                    });
                  },
                ),
              ],
            ),
            Expanded(child: _buildTagChip(bookTagList)),
          ],
        ),
      );
    }
    if (_tabController.length != bookTagList.length) {
      var index = (_tabController.index >= bookTagList.length)
          ? bookTagList.length - 1
          : _tabController.index;
      index = (index < 0) ? 0 : index;
      _tabController = TabController(
        initialIndex: index,
        length: bookTagList.length,
        vsync: this,
      );
    }
    if (bookTagList.isEmpty) {
      // Tags are added from the tag long-press menu on the detail page;
      // without a hint the empty page looks broken.
      return Scaffold(
        appBar: AppBar(elevation: 0.0),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24.0),
            child: Text(
              I18n.of(context).favorited_tag_empty_hint,
              textAlign: TextAlign.center,
            ),
          ),
        ),
        floatingActionButton: FloatingActionButton(
          onPressed: () {
            Navigator.of(context).pop();
          },
          child: Icon(Icons.close),
        ),
      );
    }
    return Scaffold(
      appBar: AppBar(
        elevation: 0.0,
        title: TabBar(
          onTap: (i) {
            HapticUtil.selectionClick();
          },
          isScrollable: true,
          controller: _tabController,
          indicatorSize: TabBarIndicatorSize.label,
          tabs: [for (var i in bookTagList) Tab(text: i)],
        ),
        actions: [
          IconButton(
            icon: Icon(Icons.undo),
            onPressed: () {
              setState(() {
                edit = true;
              });
            },
          ),
        ],
      ),
      body: TabBarView(
        controller: _tabController,
        children: [for (var j in bookTagList) ResultIllustList(word: j)],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () {
          Navigator.of(context).pop();
        },
        child: Icon(Icons.close),
      ),
      endDrawer: Drawer(
        child: ListView(
          children: [
            for (var j in bookTagList)
              ListTile(
                title: Text(j),
                onTap: () {
                  _tabController.animateTo(bookTagList.indexOf(j));
                },
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildTagChip(List<String> bookTagList) {
    return ReorderableListView(
      children: <Widget>[
        for (int index = 0; index < bookTagList.length; index += 1)
          Dismissible(
            key: Key(bookTagList[index]),
            onDismissed: (direction) {
              setState(() {
                ref
                    .read(bookTagStoreProvider.notifier)
                    .unBookTag(bookTagList[index]);
              });
            },
            confirmDismiss: (direction) async {
              await _deleteConfirm(bookTagList[index]);
              return null;
            },
            background: Container(color: Colors.red, child: Icon(Icons.delete)),
            child: ListTile(
              key: Key('$index'),
              title: Text('${bookTagList[index]}'),
            ),
          ),
      ],
      onReorderItem: (int oldIndex, int newIndex) {
        final items = [...bookTagList];
        final item = items.removeAt(oldIndex);
        items.insert(newIndex, item);
        ref.read(bookTagStoreProvider.notifier).adjustBookTag(items);
      },
    );
  }

  Future _deleteConfirm(String i) async {
    await showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: Text(I18n.of(context).delete + "$i?"),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.of(context).pop();
              },
              child: Text(I18n.of(context).cancel),
            ),
            TextButton(
              onPressed: () {
                Navigator.of(context).pop();
                ref.read(bookTagStoreProvider.notifier).unBookTag(i);
              },
              child: Text(I18n.of(context).ok),
            ),
          ],
        );
      },
    );
  }
}
