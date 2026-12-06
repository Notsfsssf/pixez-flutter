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
import 'package:pixez/component/pixez_default_header.dart';
import 'package:pixez/fluent/component/painer_card.dart';
import 'package:pixez/utils.dart';
import 'package:pixez/lighting/lighting_store.dart';
import 'package:pixez/models/user_preview.dart';
import 'package:pixez/page/painter/painter_list_store.dart';

class PainterList extends ConsumerStatefulWidget {
  final FutureGet futureGet;
  final bool isNovel;
  final Widget? header;

  const PainterList({
    Key? key,
    required this.futureGet,
    this.isNovel = false,
    this.header,
  }) : super(key: key);

  @override
  ConsumerState<PainterList> createState() => _PainterListState();
}

class _PainterListState extends ConsumerState<PainterList> {
  late EasyRefreshController _easyRefreshController;
  late ScrollController _scrollController;
  late final String _tag = '${identityHashCode(this)}';
  void Function()? _cancelLazyLoadListener;

  PainterListStore get _storeNotifier =>
      ref.read(painterListStoreProvider(_tag).notifier);

  @override
  void initState() {
    _scrollController = ScrollController();
    _easyRefreshController = EasyRefreshController(
      controlFinishLoad: true,
      controlFinishRefresh: true,
    );

    super.initState();
    // Load More Detecter
    _cancelLazyLoadListener = initializeScrollController(
      _scrollController,
      () => _storeNotifier.next(),
    );
    Future.microtask(
      () => _storeNotifier.bind(
        widget.futureGet,
        controller: _easyRefreshController,
      ),
    );
  }

  @override
  void didUpdateWidget(PainterList oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.futureGet != widget.futureGet) {
      _easyRefreshController.resetFooter();
      Future.microtask(
        () => _storeNotifier.bind(
          widget.futureGet,
          controller: _easyRefreshController,
        ),
      );
      final users = ref.read(painterListStoreProvider(_tag)).users;
      if (users.isNotEmpty) _scrollController.jumpTo(0.0);
    }
  }

  @override
  void dispose() {
    _cancelLazyLoadListener?.call();
    _scrollController.dispose();
    _easyRefreshController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final users = ref.watch(painterListStoreProvider(_tag)).users;
    return EasyRefresh(
      controller: _easyRefreshController,
      header: PixezDefault.header(context),
      onLoad: () => _storeNotifier.next(),
      onRefresh: () => _storeNotifier.fetch(),
      child: users.isNotEmpty
          ? LayoutBuilder(
              builder: (context, constraints) {
                final width = constraints.maxWidth;
                return CustomScrollView(
                  controller: _scrollController,
                  slivers: [
                    if (widget.header != null)
                      SliverToBoxAdapter(child: widget.header),
                    SliverGrid.builder(
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: (width / 300).floor(),
                        childAspectRatio: 1.60,
                      ),
                      itemBuilder: (context, index) {
                        return _itemBuilder(users, index);
                      },
                      itemCount: users.length,
                    ),
                  ],
                );
              },
            )
          : Container(),
    );
  }

  Widget _itemBuilder(List<UserPreviews> users, int index) {
    final user = users[index];
    if (widget.isNovel) return PainterCard(user: user, isNovel: widget.isNovel);
    return PainterCard(user: user);
  }
}
