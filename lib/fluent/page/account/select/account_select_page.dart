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
import 'package:pixez/fluent/component/painter_avatar.dart';
import 'package:pixez/er/leader.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/models/account.dart';
import 'package:pixez/fluent/page/login/login_page.dart';
import 'package:pixez/store/account_store.dart';

class AccountSelectPage extends ConsumerStatefulWidget {
  @override
  _AccountSelectPageState createState() => _AccountSelectPageState();
}

class _AccountSelectPageState extends ConsumerState<AccountSelectPage> {
  @override
  void initState() {
    Future.microtask(() => ref.read(accountStoreProvider.notifier).fetch());
    super.initState();
  }

  @override
  Widget build(BuildContext context) {
    final accountStore = ref.watch(accountStoreProvider);
    final now = accountStore.now;
    return ContentDialog(
      constraints: BoxConstraints(
        maxHeight: 159.0 + accountStore.accounts.length * 80.0,
        maxWidth: 368.0,
      ),
      content: ListView.builder(
        itemBuilder: (context, index) {
          AccountPersist accountPersist = accountStore.accounts[index];
          return ListTile(
            leading: PainterAvatar(
              url: accountStore.accounts[index].userImage,
              id: int.parse(accountStore.accounts[index].userId),
            ),
            title: Text(accountPersist.name),
            subtitle: Text(accountPersist.mailAddress),
            trailing: now != null && accountStore.accounts.indexOf(now) == index
                ? Icon(FluentIcons.check_mark)
                : IconButton(
                    icon: Icon(FluentIcons.delete),
                    onPressed: () {
                      ref
                          .read(accountStoreProvider.notifier)
                          .deleteSingle(accountPersist.id!);
                    },
                  ),
            onPressed: () async {
              if (now == null || accountStore.accounts.indexOf(now) != index) {
                await ref.read(accountStoreProvider.notifier).select(index);
                setState(() {});
              }
            },
          );
        },
        itemCount: accountStore.accounts.length,
      ),
      title: Text(I18n.of(context).account_change),
      actions: [
        Button(
          child: Text('添加新账户'),
          onPressed: () {
            Navigator.of(context).pop();
            Leader.push(
              context,
              LoginPage(),
              icon: Icon(FluentIcons.add),
              title: Text(I18n.of(context).login),
            );
          },
        ),
        FilledButton(
          child: Text(I18n.of(context).ok),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ],
    );
  }
}
