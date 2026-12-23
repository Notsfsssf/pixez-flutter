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
import 'package:pixez/fluent/page/novel/component/novel_lighting_list.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/lighting/lighting_store.dart';
import 'package:pixez/network/api_client.dart';
import 'package:pixez/store/account_store.dart';

class NovelBookmarkPage extends ConsumerStatefulWidget {
  final int? id;

  const NovelBookmarkPage({Key? key, this.id}) : super(key: key);

  @override
  ConsumerState<NovelBookmarkPage> createState() => _NovelBookmarkPageState();
}

class _NovelBookmarkPageState extends ConsumerState<NovelBookmarkPage> {
  String restrict = 'public';
  late FutureGet futureGet;
  late int id;

  @override
  void initState() {
    super.initState();
    id = widget.id ?? int.parse(ref.read(accountStoreProvider).now!.userId);
    futureGet = () => apiClient.getUserBookmarkNovel(id, restrict);
  }

  @override
  Widget build(BuildContext context) {
    final account = ref.watch(accountStoreProvider).now;
    if (account != null && int.parse(account.userId) == id) {
      return Column(
        children: <Widget>[
          Align(
            alignment: Alignment.centerRight,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 4.0),
              child: DropDownButton(
                leading: const Icon(FluentIcons.list),
                title: Text(
                  restrict == 'public'
                      ? I18n.of(context).public
                      : I18n.of(context).private,
                ),
                items: [
                  MenuFlyoutItem(
                    text: Text(I18n.of(context).public),
                    onPressed: () {
                      setState(() {
                        restrict = 'public';
                        futureGet = () =>
                            apiClient.getUserBookmarkNovel(id, 'public');
                      });
                    },
                  ),
                  MenuFlyoutItem(
                    text: Text(I18n.of(context).private),
                    onPressed: () {
                      setState(() {
                        restrict = 'private';
                        futureGet = () =>
                            apiClient.getUserBookmarkNovel(id, 'private');
                      });
                    },
                  ),
                ],
              ),
            ),
          ),
          Expanded(child: NovelLightingList(futureGet: futureGet)),
        ],
      );
    } else {
      return NovelLightingList(futureGet: futureGet);
    }
  }
}
