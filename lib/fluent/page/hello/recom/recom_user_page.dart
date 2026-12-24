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

import 'package:easy_refresh/easy_refresh.dart';
import 'package:fluent_ui/fluent_ui.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:pixez/component/pixez_default_header.dart';
import 'package:pixez/fluent/component/painer_card.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/page/hello/recom/recom_user_store.dart';

class RecomUserPage extends ConsumerStatefulWidget {
  const RecomUserPage({Key? key}) : super(key: key);

  @override
  _RecomUserPageState createState() => _RecomUserPageState();
}

class _RecomUserPageState extends ConsumerState<RecomUserPage> {
  late EasyRefreshController _refreshController;

  @override
  void initState() {
    _refreshController = EasyRefreshController(
      controlFinishLoad: true,
      controlFinishRefresh: true,
    );
    ref.read(recomUserStoreProvider.notifier).controller = _refreshController;
    super.initState();
  }

  @override
  void dispose() {
    ref.read(recomUserStoreProvider.notifier).controller = null;
    _refreshController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final recomUserState = ref.watch(recomUserStoreProvider);
    return ScaffoldPage(
      header: PageHeader(title: Text(I18n.of(context).recommend_for_you)),
      content: EasyRefresh(
        controller: _refreshController,
        header: PixezDefault.header(context),
        onRefresh: () => ref.read(recomUserStoreProvider.notifier).fetch(),
        onLoad: () => ref.read(recomUserStoreProvider.notifier).next(),
        child: LayoutBuilder(
          builder: (context, constraints) => GridView.builder(
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: (constraints.maxWidth / 300).floor(),
              childAspectRatio: 1.60,
            ),
            itemBuilder: (context, index) =>
                PainterCard(user: recomUserState.users[index]),
            itemCount: recomUserState.users.length,
          ),
        ),
      ),
    );
  }
}
