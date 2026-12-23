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
import 'package:pixez/fluent/page/picture/illust_items_page.dart';
import 'package:pixez/fluent/page/picture/illust_row_page.dart';
import 'package:pixez/fluent/page/picture/illust_vertical_page.dart';
import 'package:pixez/store/user_setting.dart';

class IllustLightingPage extends IllustItemsPage {
  const IllustLightingPage({
    Key? key,
    required super.id,
    super.heroString,
    super.illusts,
  }) : super(key: key);

  @override
  ConsumerState<IllustLightingPage> createState() => _IllustLightingPageState();
}

class _IllustLightingPageState extends ConsumerState<IllustLightingPage> {
  @override
  Widget build(BuildContext context) {
    final padMode = ref.watch(userSettingProvider.select((s) => s.padMode));
    switch (padMode) {
      case 0:
        MediaQueryData mediaQuery = MediaQuery.of(context);
        final ori = mediaQuery.size.width > mediaQuery.size.height;
        if (ori)
          return _buildRow();
        else
          return _buildVertical();
      case 1:
        return _buildVertical();
      case 2:
        return _buildRow();
      default:
        return Container();
    }
  }

  Widget _buildVertical() {
    return IllustVerticalPage(
      id: widget.id,
      illusts: widget.illusts,
      heroString: widget.heroString,
    );
  }

  Widget _buildRow() {
    return IllustRowPage(
      id: widget.id,
      illusts: widget.illusts,
      heroString: widget.heroString,
    );
  }
}
