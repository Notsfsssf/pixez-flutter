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

import 'dart:math';

import 'package:easy_refresh/easy_refresh.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pixez/component/illust_card.dart';
import 'package:pixez/component/pixez_default_header.dart';
import 'package:pixez/constants.dart';
import 'package:pixez/exts.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/lighting/lighting_store.dart';
import 'package:pixez/models/illust.dart';
import 'package:pixez/store/mute_store.dart';
import 'package:pixez/store/user_setting.dart';
import 'package:waterfall_flow/waterfall_flow.dart';

class WaterFallLoading extends StatefulWidget {
  const WaterFallLoading({Key? key}) : super(key: key);

  @override
  State<WaterFallLoading> createState() => _WaterFallLoadingState();
}

class _WaterFallLoadingState extends State<WaterFallLoading> {
  @override
  Widget build(BuildContext context) {
    return Container(child: Center(child: CircularProgressIndicator()));
  }
}

class LightingList extends ConsumerStatefulWidget {
  final LightSource source;
  final Widget? header;
  final bool? isNested;
  final ScrollController? scrollController;
  final String? portal;
  final bool? ai;
  final bool Function(Illusts)? filter;

  const LightingList({
    Key? key,
    required this.source,
    this.header,
    this.isNested,
    this.scrollController,
    this.portal,
    this.ai,
    this.filter,
  }) : super(key: key);

  @override
  ConsumerState<LightingList> createState() => _LightingListState();
}

class _LightingListState extends ConsumerState<LightingList> {
  late final String _tag = '${identityHashCode(this)}';
  late bool _isNested;
  late ScrollController _scrollController;
  late bool _ai;

  LightingStore get _store => ref.read(lightingStoreProvider(_tag).notifier);
  LightingState get _storeState => ref.read(lightingStoreProvider(_tag));

  @override
  void didUpdateWidget(LightingList oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.source != widget.source) {
      // Defer out of the build phase: riverpod forbids provider writes from
      // didUpdateWidget (same fix NovelLightingList already applies).
      Future.microtask(() {
        if (!mounted) return;
        _updateSource();
      });
    }
  }

  _updateSource() async {
    await _store.update(widget.source);
    // The (possibly long) refresh/scan can outlive this widget: do not touch
    // ref after unmount.
    if (!mounted) return;
    if (!_isNested &&
        _storeState.errorMessage == null &&
        !_storeState.iStores.isEmpty &&
        _scrollController.hasClients) {
      _scrollController.position.jumpTo(0.0);
    }
  }

  @override
  void initState() {
    _ai = widget.ai ?? false;
    _isNested = widget.isNested ?? false;
    _scrollController = widget.scrollController ?? ScrollController();
    _refreshController = EasyRefreshController(
      controlFinishLoad: true,
      controlFinishRefresh: true,
    );
    super.initState();
    _store.easyRefreshController = _refreshController;
    Future.microtask(() => _store.bind(widget.source, portal: widget.portal));
  }

  @override
  void dispose() {
    if (widget.scrollController == null) {
      _scrollController.dispose();
    }
    _refreshController.dispose();
    super.dispose();
  }

  bool backToTopVisible = false;

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(lightingStoreProvider(_tag));
    // Mute-filtering with hateByUser reads mute/userSetting state: watch it
    // so the list rebuilds when the filters change.
    ref.watch(muteStoreProvider);
    return Container(child: _buildContent(context, state));
  }

  late EasyRefreshController _refreshController;

  Widget _buildWithoutHeader(
    context,
    LightingState state,
    List<Illusts> illusts,
  ) {
    return NotificationListener<ScrollNotification>(
      onNotification: (ScrollNotification notification) {
        if (widget.isNested == true) {
          return true;
        }
        ScrollMetrics metrics = notification.metrics;
        if (backToTopVisible == metrics.atEdge && mounted) {
          setState(() {
            backToTopVisible = !backToTopVisible;
          });
        }
        return true;
      },
      child: EasyRefresh.builder(
        controller: _refreshController,
        header: PixezDefault.header(context),
        footer: PixezDefault.footer(context),
        scrollController: _scrollController,
        onRefresh: () {
          _store.fetch(force: true);
        },
        onLoad: () {
          _store.fetchNext();
        },
        childBuilder: (context, physics) => WaterfallFlow.builder(
          physics: physics,
          controller: widget.isNested ?? false ? null : _scrollController,
          padding: EdgeInsets.all(5.0),
          itemCount: illusts.length,
          itemBuilder: (context, index) {
            return _buildItem(illusts, index);
          },
          gridDelegate: _buildGridDelegate(),
        ),
      ),
    );
  }

  List<Illusts> _filteredIllusts(LightingState state) {
    return state.iStores.where((element) {
      if (element.hateByUser(ai: _ai)) return false;
      if (widget.filter != null && !widget.filter!(element)) {
        return false;
      }
      return true;
    }).toList();
  }

  Widget _buildContent(context, LightingState state) {
    return state.errorMessage != null
        ? _buildErrorContent(context, state)
        : state.scanning
        ? _buildScanBanner(context, state)
        : state.iStores.isNotEmpty
        ? (widget.header != null
              ? _buildWithHeader(context, state)
              : _buildWithoutHeader(context, state, _filteredIllusts(state)))
        : Container(child: state.refreshing ? WaterFallLoading() : Container());
  }

  /// Shown in place of the grid while the store scans the popular-sort window
  /// (client-side ranking without premium, see LightingStore._runClientSort).
  Widget _buildScanBanner(BuildContext context, LightingState state) {
    final target = widget.source.clientSort?.targetCount ?? state.scannedCount;
    return Center(
      child: Padding(
        padding: EdgeInsets.all(24.0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            LinearProgressIndicator(
              value: target > 0
                  ? (state.scannedCount / target).clamp(0.0, 1.0)
                  : null,
            ),
            SizedBox(height: 12.0),
            Text(
              target < 0
                  ? I18n.of(context).scanning_popular_unlimited(
                      state.scannedCount,
                    )
                  : I18n.of(context).scanning_popular(
                      state.scannedCount,
                      target,
                    ),
            ),
            SizedBox(height: 12.0),
            TextButton(
              onPressed: () => _store.finishScan(),
              child: Text(I18n.of(context).show_now),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildErrorContent(context, LightingState state) {
    final errorText = _buildErrorText(context, state);
    return Container(
      child: Column(
        mainAxisSize: MainAxisSize.max,
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: <Widget>[
          Container(height: 50),
          Padding(
            padding: const EdgeInsets.all(8.0),
            child: Text(
              ':(',
              style: Theme.of(context).textTheme.headlineMedium,
            ),
          ),
          TextButton(
            onPressed: () {
              _store.fetch(force: true);
            },
            child: Text(I18n.of(context).retry),
          ),
          Padding(padding: const EdgeInsets.all(16.0), child: Text(errorText)),
        ],
      ),
    );
  }

  String _buildErrorText(BuildContext context, LightingState state) {
    final errorMessage = state.errorMessage;
    final message = errorMessage?.contains("400") == true
        ? '${I18n.of(context).error_400_hint}\n $errorMessage'
        : '$errorMessage';
    return '(${Constants.tagName}) $message';
  }

  Widget _buildWithHeader(BuildContext context, LightingState state) {
    final illusts = _filteredIllusts(state);
    return NotificationListener<ScrollNotification>(
      onNotification: (ScrollNotification notification) {
        ScrollMetrics metrics = notification.metrics;
        if (backToTopVisible == metrics.atEdge && mounted) {
          setState(() {
            backToTopVisible = !backToTopVisible;
          });
        }
        return true;
      },
      child: EasyRefresh.builder(
        controller: _refreshController,
        scrollController: _scrollController,
        header: PixezDefault.header(context),
        footer: PixezDefault.footer(
          context,
          position: IndicatorPosition.locator,
        ),
        onRefresh: () {
          _store.fetch(force: true);
        },
        onLoad: () {
          _store.fetchNext();
        },
        childBuilder: ((context, physics) {
          return CustomScrollView(
            physics: physics,
            controller: widget.isNested ?? false ? null : _scrollController,
            slivers: [
              SliverToBoxAdapter(child: Container(child: widget.header)),
              SliverWaterfallFlow(
                gridDelegate: _buildGridDelegate(),
                delegate: SliverChildBuilderDelegate((
                  BuildContext context,
                  int index,
                ) {
                  return _buildItem(illusts, index);
                }, childCount: illusts.length),
              ),
              const FooterLocator.sliver(),
            ],
          );
        }),
      ),
    );
  }

  SliverWaterfallFlowDelegate _buildGridDelegate() {
    final userSetting = ref.watch(userSettingProvider);
    var count = 2;
    if (MediaQuery.of(context).orientation == Orientation.portrait
        ? userSetting.crossAdapt
        : userSetting.hCrossAdapt) {
      count = _buildSliderValue();
    } else {
      count = (MediaQuery.of(context).orientation == Orientation.portrait)
          ? userSetting.crossCount
          : userSetting.hCrossCount;
    }
    return SliverWaterfallFlowDelegateWithFixedCrossAxisCount(
      crossAxisCount: count,
    );
  }

  int _buildSliderValue() {
    final userSetting = ref.watch(userSettingProvider);
    final currentValue =
        (MediaQuery.of(context).orientation == Orientation.portrait
                ? userSetting.crossAdapterWidth
                : userSetting.hCrossAdapterWidth)
            .toDouble();
    var nowAdaptWidth = max(currentValue, 50.0);
    nowAdaptWidth = min(nowAdaptWidth, 2160.0);
    final screenWidth = MediaQuery.of(context).size.width;
    final result = max(screenWidth / nowAdaptWidth, 1.0).toInt();
    return result;
  }

  Widget _buildItem(List<Illusts> illusts, int index) {
    return IllustCard(
      illusts: illusts[index],
      lightingStoreTag: _tag,
      illustsList: illusts,
    );
  }
}
