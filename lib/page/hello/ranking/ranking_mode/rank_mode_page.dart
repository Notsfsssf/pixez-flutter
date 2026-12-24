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

import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:pixez/lighting/lighting_page.dart';
import 'package:pixez/lighting/lighting_store.dart';
import 'package:pixez/network/api_client.dart';
import 'package:pixez/store/top_store.dart';

class RankModePage extends ConsumerStatefulWidget {
  final String? mode;
  final String? date;
  final int? index;

  const RankModePage({Key? key, this.mode, this.date, this.index})
    : super(key: key);

  @override
  _RankModePageState createState() => _RankModePageState();
}

class _RankModePageState extends ConsumerState<RankModePage> {
  late ScrollController _scrollController;
  late StreamSubscription<String> subscription;
  late ApiForceSource source;
  var list = ["day_ai", "day_r18_ai"];

  @override
  void dispose() {
    _scrollController.dispose();
    subscription.cancel();
    super.dispose();
  }

  @override
  void initState() {
    source = ApiForceSource(
      futureGet: (e) =>
          apiClient.getIllustRanking(widget.mode!, widget.date, force: e),
      glanceKey: "rank",
    );
    _scrollController = ScrollController();
    super.initState();
    subscription = ref.read(topStoreProvider).topStream.listen((event) {
      if (event == (201 + widget.index!).toString()) {
        _scrollController.position.jumpTo(0);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return LightingList(
      scrollController: _scrollController,
      source: source,
      ai: list.contains(widget.mode ?? ""),
    );
  }
}
