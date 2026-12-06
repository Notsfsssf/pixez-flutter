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
import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:pixez/component/illust_card.dart';
import 'package:pixez/component/pixez_default_header.dart';
import 'package:pixez/component/sort_group.dart';
import 'package:pixez/exts.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/lighting/lighting_store.dart';
import 'package:pixez/network/api_client.dart';
import 'package:pixez/store/mute_store.dart';
import 'package:pixez/store/user_setting.dart';
import 'package:waterfall_flow/waterfall_flow.dart';

class WorksPage extends ConsumerStatefulWidget {
  final int id;
  final String portal;

  /// Family key of the [lightingStoreProvider] instance that backs this tab.
  final String storeTag;
  final String workType;
  final ValueChanged<String> onWorkTypeChange;

  const WorksPage({
    Key? key,
    required this.id,
    required this.storeTag,
    required this.portal,
    required this.workType,
    required this.onWorkTypeChange,
  }) : super(key: key);

  @override
  ConsumerState<WorksPage> createState() => _WorksPageState();
}

class _WorksPageState extends ConsumerState<WorksPage> {
  late EasyRefreshController _easyRefreshController;
  late String _workType;

  LightingStore get _storeNotifier =>
      ref.read(lightingStoreProvider(widget.storeTag).notifier);

  @override
  void initState() {
    _easyRefreshController = EasyRefreshController(
      controlFinishLoad: true,
      controlFinishRefresh: true,
    );
    super.initState();
    final notifier = ref.read(lightingStoreProvider(widget.storeTag).notifier);
    notifier.easyRefreshController = _easyRefreshController;
    Future.microtask(() => notifier.bind(
      ApiForceSource(
        futureGet: (bool e) =>
            apiClient.getUserIllusts(widget.id, widget.workType),
      ),
    ));
    _workType = widget.workType;
  }

  @override
  void dispose() {
    _easyRefreshController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final lightingState = ref.watch(lightingStoreProvider(widget.storeTag));
    // Re-run the mute filters below when the mute lists change.
    ref.watch(muteStoreProvider);
    return _buildContent(lightingState, context);
  }

  Widget _buildContent(LightingState lightingState, BuildContext context) {
    return lightingState.errorMessage != null && lightingState.iStores.isEmpty
        ? _buildErrorContent(lightingState, context)
        : _buildWorks(lightingState, context);
  }

  Widget _buildErrorContent(LightingState lightingState, BuildContext context) {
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
              _storeNotifier.fetch(force: true);
            },
            child: Text(I18n.of(context).retry),
          ),
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: Text(
              (lightingState.errorMessage?.contains("400") == true
                  ? '${I18n.of(context).error_400_hint}\n ${lightingState.errorMessage}'
                  : '${lightingState.errorMessage}'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildWorks(LightingState lightingState, BuildContext context) {
    return SafeArea(
      top: false,
      bottom: false,
      child: Builder(
        builder: (BuildContext context) {
          return EasyRefresh.builder(
            controller: _easyRefreshController,
            onLoad: () {
              _storeNotifier.fetchNext();
            },
            onRefresh: () {
              _storeNotifier.fetch(force: true);
            },
            header: PixezDefault.header(
              context,
              position: IndicatorPosition.locator,
              safeArea: false,
            ),
            footer: PixezDefault.footer(
              context,
              position: IndicatorPosition.locator,
            ),
            childBuilder: (context, phy) {
              return CustomScrollView(
                physics: phy,
                key: PageStorageKey<String>(widget.portal),
                slivers: [
                  SliverPinnedOverlapInjector(
                    handle: NestedScrollView.sliverOverlapAbsorberHandleFor(
                      context,
                    ),
                  ),
                  const HeaderLocator.sliver(),
                  SliverPersistentHeader(
                    delegate: SliverChipDelegate(
                      Container(child: Center(child: _buildSortChip())),
                      height: 52,
                    ),
                    pinned: true,
                  ),
                  if (lightingState.refreshing && lightingState.iStores.isEmpty)
                    SliverToBoxAdapter(
                      child: Container(
                        height: 200,
                        child: Center(child: CircularProgressIndicator()),
                      ),
                    ),
                  SliverWaterfallFlow(
                    gridDelegate: _buildGridDelegate(),
                    delegate: _buildSliverChildBuilderDelegate(
                      lightingState,
                      context,
                    ),
                  ),
                  const FooterLocator.sliver(),
                ],
              );
            },
          );
        },
      ),
    );
  }

  SliverWaterfallFlowDelegate _buildGridDelegate() {
    var count = 2;
    if (MediaQuery.of(context).orientation == Orientation.portrait
        ? ref.watch(userSettingProvider.select((state) => state.crossAdapt))
        : ref.watch(userSettingProvider.select((state) => state.hCrossAdapt))) {
      count = _buildSliderValue();
    } else {
      count = (MediaQuery.of(context).orientation == Orientation.portrait)
          ? ref.watch(userSettingProvider.select((state) => state.crossCount))
          : ref.watch(userSettingProvider.select((state) => state.hCrossCount));
    }
    return SliverWaterfallFlowDelegateWithFixedCrossAxisCount(
      crossAxisCount: count,
    );
  }

  SliverChildBuilderDelegate _buildSliverChildBuilderDelegate(
    LightingState lightingState,
    BuildContext context,
  ) {
    final iStores = lightingState.iStores
        .where((element) => !element.hateByUser(ai: false))
        .toList();
    return SliverChildBuilderDelegate((BuildContext context, int index) {
      return IllustCard(
        illusts: iStores[index],
        lightingStoreTag: widget.storeTag,
        illustsList: iStores,
      );
    }, childCount: iStores.length);
  }

  int _buildSliderValue() {
    final currentValue =
        (MediaQuery.of(context).orientation == Orientation.portrait
                ? ref.watch(
                    userSettingProvider.select(
                      (state) => state.crossAdapterWidth,
                    ),
                  )
                : ref.watch(
                    userSettingProvider.select(
                      (state) => state.hCrossAdapterWidth,
                    ),
                  ))
            .toDouble();
    var nowAdaptWidth = max(currentValue, 50.0);
    nowAdaptWidth = min(nowAdaptWidth, 2160.0);
    final screenWidth = MediaQuery.of(context).size.width;
    final result = max(screenWidth / nowAdaptWidth, 1.0).toInt();
    return result;
  }

  Widget _buildSortChip() {
    return SortGroup(
      onChange: (index) {
        final type = index == 0 ? 'illust' : 'manga';
        setState(() {
          _workType = type;
        });
        widget.onWorkTypeChange(_workType);
        _storeNotifier.update(
          ApiForceSource(
            futureGet: (bool e) => apiClient.getUserIllusts(widget.id, type),
          ),
        );
      },
      children: [I18n.of(context).illust, I18n.of(context).manga],
      initIndex: _workType == 'illust' ? 0 : 1,
    );
  }
}

class SliverPinnedOverlapInjector extends SingleChildRenderObjectWidget {
  const SliverPinnedOverlapInjector({required this.handle, Key? key})
    : super(key: key);

  final SliverOverlapAbsorberHandle handle;

  @override
  RenderSliverPinnedOverlapInjector createRenderObject(BuildContext context) {
    return RenderSliverPinnedOverlapInjector(handle: handle);
  }

  @override
  void updateRenderObject(
    BuildContext context,
    RenderSliverPinnedOverlapInjector renderObject,
  ) {
    renderObject.handle = handle;
  }
}

class RenderSliverPinnedOverlapInjector extends RenderSliver {
  RenderSliverPinnedOverlapInjector({
    required SliverOverlapAbsorberHandle handle,
  }) : _handle = handle;

  double? _currentLayoutExtent;
  double? _currentMaxExtent;

  SliverOverlapAbsorberHandle get handle => _handle;
  SliverOverlapAbsorberHandle _handle;

  set handle(SliverOverlapAbsorberHandle value) {
    if (handle == value) return;
    if (attached) {
      handle.removeListener(markNeedsLayout);
    }
    _handle = value;
    if (attached) {
      handle.addListener(markNeedsLayout);
      if (handle.layoutExtent != _currentLayoutExtent ||
          handle.scrollExtent != _currentMaxExtent)
        markNeedsLayout();
    }
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    handle.addListener(markNeedsLayout);
    if (handle.layoutExtent != _currentLayoutExtent ||
        handle.scrollExtent != _currentMaxExtent)
      markNeedsLayout();
  }

  @override
  void detach() {
    handle.removeListener(markNeedsLayout);
    super.detach();
  }

  @override
  void performLayout() {
    _currentLayoutExtent = handle.layoutExtent;

    final paintedExtent = min(
      _currentLayoutExtent!,
      constraints.remainingPaintExtent - constraints.overlap,
    );

    geometry = SliverGeometry(
      paintExtent: paintedExtent,
      maxPaintExtent: _currentLayoutExtent!,
      maxScrollObstructionExtent: _currentLayoutExtent!,
      paintOrigin: constraints.overlap,
      scrollExtent: _currentLayoutExtent!,
      layoutExtent: max(0, paintedExtent - constraints.scrollOffset),
      hasVisualOverflow: paintedExtent < _currentLayoutExtent!,
    );
  }
}

class SliverChipDelegate extends SliverPersistentHeaderDelegate {
  final Widget child;
  double height = 45;

  SliverChipDelegate(this.child, {this.height = 45});

  @override
  double get minExtent => height;

  @override
  double get maxExtent => height;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    return child;
  }

  @override
  bool shouldRebuild(SliverChipDelegate oldDelegate) {
    return false;
  }
}
