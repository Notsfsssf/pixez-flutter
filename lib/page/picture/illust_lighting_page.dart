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
import 'dart:io';
import 'dart:math' as math;

import 'package:bot_toast/bot_toast.dart';
import 'package:easy_refresh/easy_refresh.dart';
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:pixez/component/ban_page.dart';
import 'package:pixez/component/common_back_area.dart';
import 'package:pixez/component/detail_jump_button.dart';
import 'package:pixez/component/null_hero.dart';
import 'package:pixez/component/painter_avatar.dart';
import 'package:pixez/component/pixez_default_header.dart';
import 'package:pixez/component/pixiv_image.dart';
import 'package:pixez/component/star_icon.dart';
import 'package:pixez/er/illust_cacher.dart';
import 'package:pixez/er/leader.dart';
import 'package:pixez/er/lprinter.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/main.dart';
import 'package:pixez/models/ban_illust_id.dart';
import 'package:pixez/models/ban_tag.dart';
import 'package:pixez/models/illust.dart';
import 'package:pixez/page/picture/illust_about_store.dart';
import 'package:pixez/page/picture/illust_detail_content.dart';
import 'package:pixez/page/picture/illust_row_page.dart';
import 'package:pixez/page/picture/illust_store.dart';
import 'package:pixez/page/picture/picture_list_page.dart';
import 'package:pixez/page/picture/tag_for_illust_page.dart';
import 'package:pixez/page/picture/ugoira_loader.dart';
import 'package:pixez/page/picture/user_follow_button.dart';
import 'package:pixez/utils/haptic_util.dart';
import 'package:pixez/page/report/report_items_page.dart';
import 'package:pixez/page/search/result_page.dart';
import 'package:pixez/page/user/user_store.dart';
import 'package:pixez/page/user/users_page.dart';
import 'package:pixez/page/zoom/photo_zoom_page.dart';
import 'package:pixez/supportor_plugin.dart';
import 'package:pixez/translation/thumbnail_translation.dart';
import 'package:pixez/translation/widgets/inline_translation_overlay.dart';
import 'package:share_plus/share_plus.dart';

class IllustLightingPage extends StatefulWidget {
  final int id;
  final String? heroString;
  final IllustStore? store;
  final GestureDragEndCallback? onHorizontalDragEnd;

  const IllustLightingPage({
    Key? key,
    required this.id,
    this.heroString,
    this.store,
    this.onHorizontalDragEnd,
  }) : super(key: key);

  @override
  State<IllustLightingPage> createState() => _IllustLightingPageState();
}

class _IllustLightingPageState extends State<IllustLightingPage> {
  @override
  Widget build(BuildContext context) {
    switch (userSetting.padMode) {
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

  _buildVertical() {
    return IllustVerticalPage(
      id: widget.id,
      store: widget.store,
      heroString: widget.heroString,
      onHorizontalDragEnd: widget.onHorizontalDragEnd,
    );
  }

  _buildRow() {
    return IllustRowPage(
      id: widget.id,
      store: widget.store,
      heroString: widget.heroString,
      onHorizontalDragEnd: widget.onHorizontalDragEnd,
    );
  }
}

class IllustVerticalPage extends StatefulWidget {
  final int id;
  final String? heroString;
  final IllustStore? store;
  final GestureDragEndCallback? onHorizontalDragEnd;

  const IllustVerticalPage({
    Key? key,
    required this.id,
    this.heroString,
    this.store,
    this.onHorizontalDragEnd,
  }) : super(key: key);

  @override
  _IllustVerticalPageState createState() => _IllustVerticalPageState();
}

class _IllustVerticalPageState extends State<IllustVerticalPage>
    with AutomaticKeepAliveClientMixin {
  UserStore? userStore;
  late IllustStore _illustStore;
  late IllustAboutStore _aboutStore;
  late ScrollController _scrollController;
  late EasyRefreshController _refreshController;
  bool tempView = false;
  final _detailKey = GlobalKey<ScaffoldState>();

  // ---- 多页漫画就地翻译 ------------------------------------------------
  // 只处理「视口中心所在页 + 下一页」：漫画可能有几十页，整篇预翻会长时间
  // 占住端侧模型；这里按滚动位置懒加载，翻到哪翻到哪、只预取即将看到的一页。
  final Map<int, GlobalKey> _pageKeys = {};
  final Set<int> _translationErrorNotified = {};
  Timer? _pageProbeTimer;
  bool _autoTranslate = false;
  bool _showOriginalAll = false;
  int? _focusPage;
  String? _prefetchUrl;
  Object _translationOwner = Object();
  ModalRoute<dynamic>? _translationRoute;
  bool _translationRouteExited = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.of(context);
    if (identical(route, _translationRoute)) return;
    _translationRoute = route;
    route?.popped.then((_) {
      if (!mounted || !identical(route, _translationRoute)) return;
      _stopTranslationOnExit();
    });
  }

  void _stopTranslationOnExit() {
    if (_translationRouteExited) return;
    _translationRouteExited = true;
    _pageProbeTimer?.cancel();
    _endTranslationScope();
  }

  @override
  void initState() {
    _focusNode = FocusNode();
    _refreshController = EasyRefreshController(
      controlFinishLoad: true,
      controlFinishRefresh: true,
    );
    _scrollController = ScrollController();
    _illustStore = widget.store ?? IllustStore(widget.id, null);
    _illustStore.fetch();
    _aboutStore = IllustAboutStore(widget.id, _refreshController);
    super.initState();
    supportTranslateCheck();
  }

  @override
  void didUpdateWidget(covariant IllustVerticalPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.store != widget.store || oldWidget.id != widget.id) {
      _illustStore = widget.store ?? IllustStore(widget.id, null);
      _illustStore.fetch();
      _aboutStore = IllustAboutStore(widget.id, _refreshController);
      // 换作品：页码/尺寸/译文全部作废，连译如果开着就按新作品重新起一轮。
      _pageKeys.clear();
      _translationErrorNotified.clear();
      _focusPage = null;
      _endTranslationScope();
      _showOriginalAll = false;
      if (_autoTranslate) _startPageProbe();
      LPrinter.d("state change");
    }
  }

  void _loadAbout() {
    if (mounted &&
        _scrollController.hasClients &&
        _aboutStore.illusts.isEmpty &&
        !_aboutStore.fetching) {
      _aboutStore.next();
    }
  }

  Future<void> _autoBookmarkAfterSave(Illusts illust) async {
    if (!userSetting.starAfterSave) {
      return;
    }
    final targetStore = illust.id == _illustStore.id
        ? _illustStore
        : IllustStore(illust.id, illust);
    if (targetStore.state == 0) {
      await targetStore.star(
        restrict: userSetting.defaultPrivateLike ? "private" : "public",
      );
      try {
        final targetIllust = _aboutStore.illusts.firstWhere(
          (e) => e.id == illust.id,
        );
        targetIllust.isBookmarked = true;
        if (mounted) {
          setState(() {});
        }
      } catch (e) {}
    }
  }

  @override
  void dispose() {
    _stopTranslationOnExit();
    _illustStore.dispose();
    _scrollController.dispose();
    _refreshController.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  // ---- 多页漫画就地翻译的实现 -----------------------------------------

  bool _translationSupported(Illusts? illust) =>
      illust != null && illust.type != 'ugoira';

  int _translationPageCount(Illusts illust) =>
      illust.metaPages.isEmpty ? 1 : illust.metaPages.length;

  /// 单页翻译用的图：固定 large（比 medium 清晰、比 original 省内存）。
  /// 覆盖层坐标来自这张图解码后的真实像素，与页面显示的画质设置无关。
  String _translationUrlFor(Illusts illust, int index) {
    if (index >= 0 && index < illust.metaPages.length) {
      final urls = illust.metaPages[index].imageUrls;
      if (urls != null) {
        if (urls.large.isNotEmpty) return urls.large;
        if (urls.original.isNotEmpty) return urls.original;
      }
    }
    if (index == 0) {
      final single = illust.metaSinglePage?.originalImageUrl;
      if (single != null && single.isNotEmpty) return single;
    }
    return '';
  }

  List<String> _translationCachedFallbacks(Illusts illust, int index) {
    if (index >= 0 && index < illust.metaPages.length) {
      final urls = illust.metaPages[index].imageUrls;
      if (urls != null) return [urls.original, urls.medium];
    }
    if (index == 0) return [illust.imageUrls.large, illust.imageUrls.medium];
    return const [];
  }

  GlobalKey _pageKey(int index) =>
      _pageKeys.putIfAbsent(index, () => GlobalKey());

  /// 视口中心落在哪一页：用已构建条目的 RenderBox 实测，而不是按元数据
  /// 推算高度——漫画每页长短不一，元数据只有第一页的尺寸。
  /// 没构建（离屏）的条目没有 Key 上下文，自然不在候选里，这正好实现
  /// 「只加载当前页与即将划到的一页」。
  int? _visiblePageIndex() {
    if (_pageKeys.isEmpty) return null;
    final size = MediaQuery.of(context).size;
    final center = size.height / 2;
    int? best;
    var bestOverlap = 0.0;
    for (final entry in _pageKeys.entries) {
      final render = entry.value.currentContext?.findRenderObject();
      if (render is! RenderBox || !render.attached || !render.hasSize) continue;
      final origin = render.localToGlobal(Offset.zero);
      // 横向也要判断：PageView 里左右相邻的作品被 KeepAlive 保活，
      // 纵向行高同样覆盖屏幕中心，不排掉的话会在后台替别的作品翻译。
      if (origin.dx + render.size.width <= 0 || origin.dx >= size.width) {
        continue;
      }
      final top = origin.dy;
      final bottom = top + render.size.height;
      if (top <= center && bottom >= center) return entry.key;
      final overlap = math.min(bottom, size.height) - math.max(top, 0.0);
      if (overlap > bestOverlap) {
        bestOverlap = overlap;
        best = entry.key;
      }
    }
    return best;
  }

  void _toggleAutoTranslate() {
    final enabled = !_autoTranslate;
    setState(() {
      _autoTranslate = enabled;
      if (enabled) {
        _showOriginalAll = false;
        _focusPage = null;
      }
    });
    if (enabled) {
      _startPageProbe();
      BotToast.showText(text: '连译已开启：只翻当前页，并预取下一页');
    } else {
      _pageProbeTimer?.cancel();
      _pageProbeTimer = null;
      _endTranslationScope();
    }
  }

  /// 400ms 轮询一次视口中心页：图片加载会改变列表高度，只靠滚动事件
  /// 会漏掉「停在原地但布局变了」的情况。开销只是遍历十几个 Key 的
  /// RenderBox，可忽略。
  void _startPageProbe() {
    _pageProbeTimer?.cancel();
    _pageProbeTimer = Timer.periodic(
      const Duration(milliseconds: 400),
      (_) => _updateFocusPage(),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) => _updateFocusPage());
  }

  void _updateFocusPage() {
    if (!mounted || _translationRouteExited || !_autoTranslate) return;
    final illust = _illustStore.illusts;
    if (illust == null || !_translationSupported(illust)) return;
    final index = _visiblePageIndex();
    if (index == _focusPage) return;
    final previous = _focusPage;
    _focusPage = index;
    if (index == null) {
      _cancelPrefetch();
      return;
    }
    if (previous != null) {
      ThumbnailTranslationService.instance.cancelPending(
        _translationUrlFor(illust, previous),
        owner: _translationOwner,
      );
    }
    _cancelPrefetch(keep: _translationUrlFor(illust, index));
    unawaited(_translateFocusedPage(illust, index));
  }

  void _endTranslationScope() {
    final owner = _translationOwner;
    _translationOwner = Object();
    _prefetchUrl = null;
    // ChangeNotifier 的监听者可能还处在本帧的销毁或重建过程中。
    scheduleMicrotask(() => ThumbnailTranslationService.instance.cancelOwner(owner));
  }
  void _cancelPrefetch({String? keep}) {
    final url = _prefetchUrl;
    _prefetchUrl = null;
    if (url != null && url != keep) {
      final owner = _translationOwner;
      scheduleMicrotask(
        () => ThumbnailTranslationService.instance.cancelPrefetch(url, owner: owner),
      );
    }
  }

  /// 当前页 OCR 结束后预取下一页，不等当前页译完。
  Future<void> _translateFocusedPage(Illusts illust, int index) async {
    final owner = _translationOwner;
    await _translatePage(illust, index);
    if (!mounted ||
        !identical(owner, _translationOwner) ||
        !_autoTranslate ||
        widget.id != illust.id ||
        _focusPage != index ||
        _visiblePageIndex() != index) {
      return;
    }
    final next = index + 1;
    if (next >= _translationPageCount(illust)) return;
    _prefetchUrl = _translationUrlFor(illust, next);
    unawaited(_translatePage(illust, next, prefetch: true));
  }

  Future<void> _translatePage(
    Illusts illust,
    int index, {
    bool prefetch = false,
  }) async {
    if (_translationRouteExited) return;
    final owner = _translationOwner;
    final url = _translationUrlFor(illust, index);
    if (url.isEmpty) return;
    final service = ThumbnailTranslationService.instance;
    final entry = service.entryFor(url);
    if (entry.state == ThumbTranslationState.done) return;
    if (entry.state == ThumbTranslationState.empty) {
      // 预览图可能漏字；高清图后来进缓存时，重新进入这一页可以再识别。
      if (prefetch ||
          !entry.retryWithPreferredImage ||
          !await service.hasPreferredImageCached(url)) {
        return;
      }
      if (!mounted ||
          !identical(owner, _translationOwner) ||
          !_autoTranslate ||
          _focusPage != index ||
          widget.id != illust.id) {
        return;
      }
    }
    final translation = service.translate(
      url,
      cachedFallbackUrls: _translationCachedFallbacks(illust, index),
      prefetch: prefetch,
      owner: owner,
    );
    if (!prefetch) {
      unawaited(
        translation.then((_) {
          if (!mounted ||
              !identical(owner, _translationOwner) ||
              !_autoTranslate ||
              widget.id != illust.id ||
              _focusPage != index) {
            return;
          }
          final after = service.entryFor(url);
          if (after.state != ThumbTranslationState.error) {
            _translationErrorNotified.remove(index);
            return;
          }
          if (!_translationErrorNotified.add(index)) return;
          final reason = after.error ?? '';
          BotToast.showText(
            text:
                '第 ${index + 1} 页翻译失败'
                '${reason.isEmpty ? '' : '：${reason.length > 120 ? reason.substring(0, 120) : reason}'}',
          );
        }),
      );
    }
    await service.whenRecognized(url);
  }

  bool _hasAnyBlocks(Illusts illust) {
    final service = ThumbnailTranslationService.instance;
    final count = _translationPageCount(illust);
    for (var i = 0; i < count; i++) {
      final url = _translationUrlFor(illust, i);
      if (url.isNotEmpty && service.hasBlocks(url)) return true;
    }
    return false;
  }

  /// 把译文覆盖层贴到单页上。覆盖层不接手势，点图仍然进 zoom。
  Widget _withInlineTranslation(Illusts illust, int index, Widget child) {
    if (!_translationSupported(illust)) return child;
    final url = _translationUrlFor(illust, index);
    if (url.isEmpty) return child;
    return Stack(
      children: [
        child,
        Positioned.fill(
          child: IgnorePointer(
            child: AnimatedBuilder(
              animation: ThumbnailTranslationService.instance,
              builder: (context, _) {
                final entry = ThumbnailTranslationService.instance.entryFor(
                  url,
                );
                if (entry.blocks.isEmpty || _showOriginalAll) {
                  return const SizedBox.shrink();
                }
                return InlineTranslationOverlay(
                  blocks: entry.blocks,
                  originalSize: entry.originalSize,
                );
              },
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildAppbar() {
    return Column(
      children: [
        Container(height: MediaQuery.of(context).padding.top),
        Container(
          child: Row(
            mainAxisSize: MainAxisSize.max,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              CommonBackArea(),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (_translationSupported(_illustStore.illusts))
                    AnimatedBuilder(
                      animation: ThumbnailTranslationService.instance,
                      builder: (context, _) {
                        final illust = _illustStore.illusts;
                        if (illust == null) return const SizedBox.shrink();
                        final hasBlocks = _hasAnyBlocks(illust);
                        final service = ThumbnailTranslationService.instance;
                        final focusUrl = _focusPage == null
                            ? ''
                            : _translationUrlFor(illust, _focusPage!);
                        final running =
                            _autoTranslate &&
                            focusUrl.isNotEmpty &&
                            (service.isRunning(focusUrl) ||
                                service.entryFor(focusUrl).state ==
                                    ThumbTranslationState.running);
                        return Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (hasBlocks)
                              IconButton(
                                tooltip: _showOriginalAll ? '显示译文' : '显示原文',
                                icon: Icon(
                                  _showOriginalAll
                                      ? Icons.g_translate
                                      : Icons.image_outlined,
                                ),
                                onPressed: () => setState(
                                  () => _showOriginalAll = !_showOriginalAll,
                                ),
                              ),
                            IconButton(
                              tooltip: _autoTranslate
                                  ? '停止连译'
                                  : '连译：只翻当前页，并预取下一页',
                              icon: running
                                  ? const SizedBox(
                                      width: 18,
                                      height: 18,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    )
                                  : Icon(
                                      Icons.translate,
                                      color: _autoTranslate
                                          ? Theme.of(
                                              context,
                                            ).colorScheme.primary
                                          : null,
                                    ),
                              onPressed: _toggleAutoTranslate,
                            ),
                          ],
                        );
                      },
                    ),
                  DetailJumpButton(
                    anchorKey: _detailKey,
                    scrollController: _scrollController,
                  ),
                  Builder(
                    builder: (buttonContext) {
                      return IconButton(
                        icon: Icon(Icons.more_vert),
                        onPressed: () {
                          HapticUtil.selectionClick();
                          buildShowModalBottomSheet(
                            buttonContext,
                            _illustStore.illusts!,
                          );
                        },
                      );
                    },
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  late FocusNode _focusNode;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return _buildBody(context);
  }

  Widget _buildBody(BuildContext context) {
    return Container(
      child: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onTap: () {
          FocusManager.instance.primaryFocus?.unfocus();
        },
        child: Scaffold(
          extendBody: true,
          extendBodyBehindAppBar: true,
          floatingActionButton: GestureDetector(
            onLongPress: () {
              _showBookMarkTag();
            },
            onHorizontalDragEnd: (DragEndDetails detail) {
              if (widget.onHorizontalDragEnd != null) {
                widget.onHorizontalDragEnd!(detail);
              }
            },
            child: Observer(
              builder: (context) {
                return Visibility(
                  visible: _illustStore.errorMessage == null,
                  child: FloatingActionButton(
                    heroTag: widget.id,
                    onPressed: () async {
                      if (userSetting.saveAfterStar &&
                          (_illustStore.state == 0)) {
                        saveStore.saveImage(_illustStore.illusts!);
                      }
                      // TODO: 添加配置项 开关和过滤器
                      final List<String>? tags;
                      if (userSetting.autoTagWhenStar) {
                        final filters = [RegExp(r"\d+users入り")];
                        tags = _illustStore.illusts!.tags
                            .map((tag) => tag.name)
                            .where(
                              (tag) =>
                                  !filters.any((regex) => regex.hasMatch(tag)),
                            )
                            .toList();
                      } else {
                        tags = null;
                      }
                      bool success = await _illustStore.star(
                        restrict: userSetting.defaultPrivateLike
                            ? "private"
                            : "public",
                        tags: tags,
                      );
                      if (success && userSetting.followAfterStar) {
                        bool followSuccess = await _illustStore.followAfterStar();
                        if (followSuccess) {
                          userStore?.isFollow = true;
                          BotToast.showText(
                            text:
                                "${_illustStore.illusts!.user.name} ${I18n.of(context).followed}",
                          );
                        }
                      }
                    },
                    child: Observer(
                      builder: (_) {
                        return StarIcon(state: _illustStore.state);
                      },
                    ),
                  ),
                );
              },
            ),
          ),
          body: Observer(
            builder: (_) {
              final banWidget = banLogic(context);
              if (banWidget != null) {
                return banWidget;
              }
              return Container(
                child: Stack(
                  children: [
                    _buildContent(context, _illustStore.illusts),
                    _buildAppbar(),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget? banLogic(BuildContext context) {
    if (tempView) return null;
    for (var i in muteStore.banillusts) {
      if (i.illustId == widget.id.toString()) {
        return BanPage(
          name: "${I18n.of(context).illust}\n${i.name}\n",
          onPressed: () {
            setState(() {
              tempView = true;
            });
          },
        );
      }
    }
    if (_illustStore.illusts != null) {
      for (var j in muteStore.banUserIds) {
        if (j.userId == _illustStore.illusts!.user.id.toString()) {
          return BanPage(
            name: "${I18n.of(context).painter}\n${j.name}\n",
            onPressed: () {
              setState(() {
                tempView = true;
              });
            },
          );
        }
      }
      for (var t in muteStore.banTags) {
        final tags = _illustStore.illusts!.tags;
        for (var t1 in tags) {
          if (t.isRegexMatch(t1.name)) {
            return BanPage(
              name: "${I18n.of(context).tag}\n${t.name}\n",
              onPressed: () {
                setState(() {
                  tempView = true;
                });
              },
            );
          }
        }
        final allText = tags.map((e) => '#${e.name}').join('');
        if (t.isRegexMatch(allText)) {
          return BanPage(
            name: "${I18n.of(context).tag}\n${t.name}\n",
            onPressed: () {
              setState(() {
                tempView = true;
              });
            },
          );
        }
      }
    }
    return null;
  }

  bool supportTranslate = false;

  Future<void> supportTranslateCheck() async {
    if (!Platform.isAndroid) return;
    bool results = await SupportorPlugin.processText();
    if (mounted) {
      setState(() {
        supportTranslate = results;
      });
    }
  }

  Widget colorText(String text, BuildContext context) {
    return SelectionArea(
      child: Text(
        text,
        style: TextStyle(
          color: Theme.of(context).colorScheme.secondary,
          fontSize: 12,
        ),
      ),
    );
  }

  Widget _buildContent(BuildContext context, Illusts? data) {
    if (_illustStore.errorMessage != null) return _buildErrorContent(context);
    if (data == null)
      return Container(
        child: Center(
          child: CircularProgressIndicator(
            color: Theme.of(context).colorScheme.secondary,
          ),
        ),
      );
    if (userStore == null) userStore = UserStore(data.user.id, null, data.user);
    return EasyRefresh(
      controller: _refreshController,
      header: PixezDefault.header(context),
      footer: PixezDefault.footer(context),
      onLoad: () {
        _aboutStore.next();
      },
      child: CustomScrollView(
        controller: _scrollController,
        slivers: [
          if (userSetting.isBangs || ((data.width / data.height) > 5))
            SliverToBoxAdapter(
              child: Container(height: MediaQuery.of(context).padding.top),
            ),
          ..._buildPhotoList(data),
          SliverToBoxAdapter(
            child: SizedBox.shrink(key: _detailKey),
          ),
          SliverToBoxAdapter(
            child: IllustDetailContent(
              illusts: data,
              userStore: userStore,
              illustStore: _illustStore,
              loadAbout: () {
                _loadAbout();
              },
            ),
          ),
          SliverGrid(
            delegate: SliverChildBuilderDelegate((
              BuildContext context,
              int index,
            ) {
              var list = _aboutStore.illusts
                  .map((element) => IllustStore(element.id, element))
                  .toList();
              return InkWell(
                onTap: () {
                  HapticUtil.selectionClick();
                  Leader.push(
                    context,
                    PictureListPage(
                      iStores: list,
                      lightingStore: null,
                      store: list[index],
                    ),
                  );
                },
                onLongPress: () async {
                  HapticUtil.heavy();
                  if (userSetting.longPressSaveConfirm) {
                    final result = await showDialog(
                      context: context,
                      builder: (context) {
                        return AlertDialog(
                          title: Text(I18n.of(context).save),
                          content: Text(list[index].illusts?.title ?? ""),
                          actions: <Widget>[
                            TextButton(
                              child: Text(I18n.of(context).cancel),
                              onPressed: () {
                                Navigator.of(context).pop(false);
                              },
                            ),
                            TextButton(
                              child: Text(I18n.of(context).ok),
                              onPressed: () {
                                Navigator.of(context).pop(true);
                              },
                            ),
                          ],
                        );
                      },
                    );
                    if (!result) {
                      return;
                    }
                  }
                  final illust = _aboutStore.illusts[index];
                  saveStore.saveImage(illust);
                  await _autoBookmarkAfterSave(illust);
                },
                child: PixivImage(
                  _aboutStore.illusts[index].imageUrls.squareMedium,
                  enableMemoryCache: false,
                ),
              );
            }, childCount: _aboutStore.illusts.length),
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3,
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _buildPhotoList(Illusts data) {
    final height =
        ((data.height.toDouble() / data.width) *
        MediaQuery.of(context).size.width);
    return [
      if (data.type == "ugoira")
        SliverToBoxAdapter(
          child: NullHero(
            tag: widget.heroString,
            child: UgoiraLoader(id: widget.id, illusts: data),
          ),
        ),
      if (data.type != "ugoira")
        data.pageCount == 1
            ? SliverList(
                delegate: SliverChildBuilderDelegate((
                  BuildContext context,
                  int index,
                ) {
                  String url = data.illustDetailUrl;
                  if (data.type == "manga") {
                    url = data.managaDetailUrl;
                  }
                  Widget placeWidget = Container(height: height);
                  return InkWell(
                    onLongPress: () {
                      _pressSave(data, 0);
                    },
                    onTap: () {
                      Leader.push(
                        context,
                        PhotoZoomPage(
                          index: 0,
                          illusts: data,
                          illustStore: _illustStore,
                        ),
                      );
                    },
                    child: KeyedSubtree(
                      key: _pageKey(0),
                      child: _withInlineTranslation(
                        data,
                        0,
                        NullHero(
                          tag: widget.heroString,
                          child: PixivImage(
                            url,
                            fade: false,
                            width: MediaQuery.of(context).size.width,
                            cacheHeaderData: PixEzCacheHeaderData(
                              key: '${data.id}_0',
                              quality: IllustQualityExtension.fromValue(
                                data.type == "manga"
                                    ? userSetting.mangaQuality
                                    : userSetting.pictureQuality,
                              ),
                            ),
                            placeWidget: (url != data.imageUrls.medium)
                                ? PixivImage(
                                    data.imageUrls.medium,
                                    width: MediaQuery.of(context).size.width,
                                    placeWidget: placeWidget,
                                    fade: false,
                                  )
                                : placeWidget,
                          ),
                        ),
                      ),
                    ),
                  );
                }, childCount: 1),
              )
            : SliverList(
                delegate: SliverChildBuilderDelegate((
                  BuildContext context,
                  int index,
                ) {
                  return InkWell(
                    onLongPress: () {
                      _pressSave(data, index);
                    },
                    onTap: () {
                      Leader.push(
                        context,
                        PhotoZoomPage(
                          index: index,
                          illusts: data,
                          illustStore: _illustStore,
                        ),
                      );
                    },
                    child: KeyedSubtree(
                      key: _pageKey(index),
                      child: _withInlineTranslation(
                        data,
                        index,
                        _buildIllustsItem(index, data, height),
                      ),
                    ),
                  );
                }, childCount: data.metaPages.length),
              ),
    ];
  }

  Center _buildErrorContent(BuildContext context) {
    return Center(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        mainAxisAlignment: MainAxisAlignment.center,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.all(8.0),
            child: Text(
              ':(',
              style: Theme.of(context).textTheme.headlineMedium,
            ),
          ),
          Text('${_illustStore.errorMessage}', maxLines: 5),
          ElevatedButton(
            onPressed: () {
              _illustStore.fetch();
            },
            child: Text(I18n.of(context).refresh),
          ),
        ],
      ),
    );
  }

  Widget _buildIllustsItem(int index, Illusts illust, double height) {
    if (illust.type == "manga") {
      String url = illust.managaDetailImageUrl(index);
      if (index == 0)
        return NullHero(
          child: PixivImage(
            url,
            placeWidget: PixivImage(
              illust.metaPages[index].imageUrls!.medium,
              width: MediaQuery.of(context).size.width,
              fade: false,
            ),
            cacheHeaderData: PixEzCacheHeaderData(
              key: '${illust.id}_${index}',
              quality: IllustQualityExtension.fromValue(
                userSetting.mangaQuality,
              ),
            ),
            width: MediaQuery.of(context).size.width,
            fade: false,
          ),
          tag: widget.heroString,
        );
      return PixivImage(
        url,
        fade: false,
        width: MediaQuery.of(context).size.width,
        cacheHeaderData: PixEzCacheHeaderData(
          key: '${illust.id}_${index}',
          quality: IllustQualityExtension.fromValue(userSetting.mangaQuality),
        ),
        placeWidget: Container(
          height: height,
          child: Center(
            child: Text(
              '$index',
              style: Theme.of(context).textTheme.headlineMedium,
            ),
          ),
        ),
      );
    }
    return index == 0
        ? (userSetting.pictureQuality >= 1
              ? NullHero(
                  child: PixivImage(
                    illust.illustDetailImageUrl(index),
                    placeWidget: PixivImage(
                      illust.metaPages[index].imageUrls!.medium,
                      fade: false,
                    ),
                    fade: false,
                    cacheHeaderData: PixEzCacheHeaderData(
                      key: '${illust.id}_${index}',
                      quality: IllustQualityExtension.fromValue(
                        userSetting.pictureQuality,
                      ),
                    ),
                  ),
                  tag: widget.heroString,
                )
              : NullHero(
                  child: PixivImage(
                    illust.metaPages[index].imageUrls!.medium,
                    fade: false,
                    cacheHeaderData: PixEzCacheHeaderData(
                      key: '${illust.id}_${index}',
                      quality: IllustQuality.medium,
                    ),
                  ),
                  tag: widget.heroString,
                ))
        : PixivImage(
            illust.illustDetailImageUrl(index),
            cacheHeaderData: PixEzCacheHeaderData(
              key: '${illust.id}_${index}',
              quality: IllustQualityExtension.fromValue(
                userSetting.pictureQuality,
              ),
            ),
            fade: false,
            placeWidget: Container(
              height: height,
              child: Center(
                child: Text(
                  '$index',
                  style: Theme.of(context).textTheme.headlineMedium,
                ),
              ),
            ),
          );
  }

  Future _longPressTag(BuildContext context, Tags f) async {
    switch (await showDialog(
      context: context,
      builder: (BuildContext context) {
        return SimpleDialog(
          title: RichText(
            text: TextSpan(
              children: [
                TextSpan(
                  text: "${f.name}",
                  style: Theme.of(context).textTheme.bodyLarge!.copyWith(
                    color: Theme.of(context).colorScheme.primary,
                  ),
                ),
                if (f.translatedName != null)
                  TextSpan(
                    text: "\n${"${f.translatedName}"}",
                    style: Theme.of(context).textTheme.bodyLarge!,
                  ),
              ],
            ),
          ),
          children: <Widget>[
            SimpleDialogOption(
              onPressed: () {
                Navigator.pop(context, 0);
              },
              child: Text(I18n.of(context).ban),
            ),
            SimpleDialogOption(
              onPressed: () {
                Navigator.pop(context, 1);
              },
              child: Text(I18n.of(context).bookmark),
            ),
            SimpleDialogOption(
              onPressed: () {
                Navigator.pop(context, 2);
              },
              child: Text(I18n.of(context).copy),
            ),
          ],
        );
      },
    )) {
      case 0:
        {
          muteStore.insertBanTag(
            BanTagPersist(name: f.name, translateName: f.translatedName ?? ""),
          );
        }
        break;
      case 1:
        {
          bookTagStore.bookTag(f.name);
        }
        break;
      case 2:
        {
          HapticUtil.light();
          await Clipboard.setData(ClipboardData(text: f.name));
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              duration: Duration(seconds: 1),
              content: Text(I18n.of(context).copied_to_clipboard),
            ),
          );
        }
    }
  }

  Widget buildRow(BuildContext context, Tags f) {
    return GestureDetector(
      onLongPress: () async {
        HapticUtil.heavy();
        await _longPressTag(context, f);
      },
      onTap: () {
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (context) {
              return ResultPage(
                word: f.name,
                translatedName: f.translatedName ?? "",
              );
            },
          ),
        );
      },
      child: Container(
        height: 25,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.primaryContainer,
          borderRadius: const BorderRadius.all(Radius.circular(12.5)),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            RichText(
              textAlign: TextAlign.start,
              overflow: TextOverflow.ellipsis,
              maxLines: 1,
              text: TextSpan(
                text: "#${f.name}",
                children: [
                  TextSpan(
                    text: " ",
                    style: Theme.of(
                      context,
                    ).textTheme.titleSmall!.copyWith(fontSize: 12),
                  ),
                  if (f.translatedName != null)
                    TextSpan(
                      text: "${f.translatedName}",
                      style: Theme.of(
                        context,
                      ).textTheme.titleSmall!.copyWith(fontSize: 12),
                    ),
                ],
                style: Theme.of(context).textTheme.titleSmall!.copyWith(
                  color: Theme.of(context).colorScheme.primary,
                  fontSize: 12,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildNameAvatar(BuildContext context, Illusts illust) {
    if (userStore == null)
      userStore = UserStore(illust.user.id, null, illust.user);
    return Observer(
      builder: (_) {
        Future.delayed(Duration(seconds: 2), () {
          _loadAbout();
        });
        return InkWell(
          onTap: () async {
            await _push2UserPage(context, illust);
          },
          child: Row(
            mainAxisAlignment: MainAxisAlignment.start,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: <Widget>[
              Padding(
                child: Hero(
                  tag:
                      illust.user.profileImageUrls.medium +
                      this.hashCode.toString(),
                  child: PainterAvatar(
                    url: illust.user.profileImageUrls.medium,
                    id: illust.user.id,
                    size: Size(32, 32),
                    onTap: () async {
                      await Leader.push(
                        context,
                        UsersPage(
                          id: illust.user.id,
                          userStore: userStore,
                          heroTag: this.hashCode.toString(),
                        ),
                      );
                      _illustStore.illusts!.user.isFollowed =
                          userStore!.isFollow;
                    },
                  ),
                ),
                padding: EdgeInsets.only(left: 16.0),
              ),
              Expanded(
                child: Padding(
                  padding: EdgeInsets.all(12.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.start,
                    children: <Widget>[
                      Hero(
                        tag: illust.user.name + this.hashCode.toString(),
                        child: SelectionArea(
                          child: Text(
                            illust.user.name,
                            style: TextStyle(
                              fontSize: 14,
                              color: Theme.of(
                                context,
                              ).textTheme.bodySmall!.color,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              UserFollowButton(
                id: illust.user.id,
                followed:
                    userStore?.isFollow ?? illust.user.isFollowed ?? false,
                onPressed: () async {
                  await userStore?.follow();
                  if (userStore?.isFollow != null) {
                    _illustStore.illusts?.user.isFollowed = userStore?.isFollow;
                  }
                },
                onConfirm: (follow, restrict) {
                  userStore?.followWithRestrict(follow, restrict);
                  if (userStore?.isFollow != null) {
                    _illustStore.illusts?.user.isFollowed = userStore?.isFollow;
                  }
                },
              ),
              SizedBox(width: 12),
            ],
          ),
        );
      },
    );
  }

  Future<void> _push2UserPage(BuildContext context, Illusts illust) async {
    await Leader.push(
      context,
      UsersPage(
        id: illust.user.id,
        userStore: userStore,
        heroTag: this.hashCode.toString(),
      ),
    );
    _illustStore.illusts!.user.isFollowed = userStore!.isFollow;
  }

  Future<void> _pressSave(Illusts illust, int index) async {
    HapticUtil.heavy();
    if (userSetting.illustDetailSaveSkipLongPress) {
      saveStore.saveImage(illust, index: index);
      await _autoBookmarkAfterSave(illust);
      return;
    }
    showModalBottomSheet(
      context: context,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (c1) {
        return Container(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              illust.metaPages.isNotEmpty
                  ? ListTile(
                      title: Text(I18n.of(context).muti_choice_save),
                      leading: Icon(Icons.save),
                      onTap: () async {
                        Navigator.of(context).pop();
                        _showMutiChoiceDialog(illust, context);
                      },
                    )
                  : Container(),
              ListTile(
                leading: Icon(Icons.save_alt),
                onTap: () async {
                  Navigator.of(context).pop();
                  saveStore.saveImage(illust, index: index);
                  await _autoBookmarkAfterSave(illust);
                },
                onLongPress: () async {
                  Navigator.of(context).pop();
                  saveStore.saveImage(illust, index: index);
                },
                title: Text(I18n.of(context).save),
              ),
              ListTile(
                leading: Icon(Icons.cancel),
                onTap: () => Navigator.of(context).pop(),
                title: Text(I18n.of(context).cancel),
              ),
              Container(height: MediaQuery.of(c1).padding.bottom),
            ],
          ),
        );
      },
    );
  }

  Future _showMutiChoiceDialog(Illusts illust, BuildContext context) async {
    List<bool> indexs = [];
    bool allOn = false;
    for (int i = 0; i < illust.metaPages.length; i++) {
      indexs.add(false);
    }
    final result = await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16.0)),
      ),
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return SafeArea(
              child: SizedBox(
                height: MediaQuery.of(context).size.height * 0.8,
                child: Column(
                  children: [
                    Container(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        child: Text(illust.title),
                      ),
                    ),
                    Expanded(
                      child: GridView.builder(
                        itemBuilder: (context, index) {
                          final data = illust.metaPages[index];
                          return Container(
                            child: Padding(
                              padding: const EdgeInsets.all(8.0),
                              child: InkWell(
                                onTap: () {
                                  setDialogState(() {
                                    indexs[index] = !indexs[index];
                                  });
                                },
                                onLongPress: () {
                                  Leader.push(
                                    context,
                                    PhotoZoomPage(
                                      index: index,
                                      illusts: illust,
                                      illustStore: _illustStore,
                                    ),
                                  );
                                },
                                child: Stack(
                                  children: [
                                    PixivImage(
                                      data.imageUrls!.squareMedium,
                                      placeWidget: Container(
                                        child: Center(
                                          child: Text(index.toString()),
                                        ),
                                      ),
                                    ),
                                    Align(
                                      alignment: Alignment.bottomRight,
                                      child: Visibility(
                                        visible: indexs[index],
                                        child: Padding(
                                          padding: const EdgeInsets.all(4.0),
                                          child: Icon(
                                            Icons.check_circle,
                                            color: Colors.green,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        },
                        itemCount: illust.metaPages.length,
                        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 3,
                        ),
                      ),
                    ),
                    ListTile(
                      leading: Icon(
                        !allOn
                            ? Icons.check_circle_outline
                            : Icons.check_circle,
                      ),
                      title: Text(I18n.of(context).all),
                      onTap: () {
                        allOn = !allOn;
                        for (var i = 0; i < indexs.length; i++) {
                          indexs[i] = allOn;
                        }
                        setDialogState(() {});
                      },
                    ),
                    ListTile(
                      leading: Icon(Icons.save),
                      title: Text(I18n.of(context).save),
                      onTap: () async {
                        Navigator.of(context).pop("OK");
                        if (userSetting.starAfterSave &&
                            (_illustStore.state == 0)) {
                          bool success = await _illustStore.star(
                            restrict: userSetting.defaultPrivateLike
                                ? "private"
                                : "public",
                          );
                          if (success && userSetting.followAfterStar) {
                            await _illustStore.followAfterStar();
                          }
                        }
                      },
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
    switch (result) {
      case "OK":
        {
          saveStore.saveChoiceImage(illust, indexs);
        }
    }
  }

  Future buildShowModalBottomSheet(BuildContext context, Illusts illusts) {
    final buttonBox = context.findRenderObject() as RenderBox?;
    final shareOrigin = buttonBox != null
        ? buttonBox.localToGlobal(Offset.zero) & buttonBox.size
        : null;
    return showGeneralDialog(
      context: context,
      barrierDismissible: true,
      barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
      barrierColor: Colors.black.withValues(alpha: 0.35),
      transitionDuration: const Duration(milliseconds: 180),
      pageBuilder: (dialogContext, animation, secondaryAnimation) {
        final width =
            (MediaQuery.sizeOf(dialogContext).width - 24).clamp(0.0, 320.0);
        return SafeArea(
          child: Align(
            alignment: Alignment.topRight,
            child: Padding(
              padding: const EdgeInsets.only(top: 4, right: 12, left: 12),
              child: Material(
                color: Theme.of(dialogContext).colorScheme.surface,
                elevation: 8,
                shadowColor: Colors.black26,
                borderRadius: BorderRadius.circular(14),
                clipBehavior: Clip.antiAlias,
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: width,
                    maxHeight: MediaQuery.sizeOf(dialogContext).height * 0.75,
                  ),
                  child: SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        SizedBox(height: 8),
                        _buildNameAvatar(dialogContext, illusts),
                        if (illusts.metaPages.isNotEmpty)
                          ListTile(
                            title: Text(I18n.of(dialogContext).muti_choice_save),
                            leading: Icon(Icons.save),
                            onTap: () async {
                              Navigator.of(dialogContext).pop();
                              _showMutiChoiceDialog(illusts, context);
                            },
                          ),
                        ListTile(
                          title: Text(I18n.of(dialogContext).copymessage),
                          leading: Icon(Icons.local_library),
                          onTap: () async {
                            final str =
                                userSetting.illustToShareInfoText(illusts);
                            await Clipboard.setData(ClipboardData(text: str));
                            BotToast.showText(
                              text: I18n.of(dialogContext).copied_to_clipboard,
                            );
                            Navigator.of(dialogContext).pop();
                          },
                        ),
                        ListTile(
                          title: Text(I18n.of(dialogContext).share),
                          leading: Icon(Icons.share),
                          onTap: () {
                            Navigator.of(dialogContext).pop();
                            SharePlus.instance.share(
                              ShareParams(
                                text:
                                    "https://www.pixiv.net/artworks/${widget.id}",
                                sharePositionOrigin: shareOrigin,
                              ),
                            );
                          },
                        ),
                        ListTile(
                          leading: Icon(Icons.link),
                          title: Text(I18n.of(dialogContext).link),
                          onTap: () async {
                            await Clipboard.setData(
                              ClipboardData(
                                text:
                                    "https://www.pixiv.net/artworks/${widget.id}",
                              ),
                            );
                            BotToast.showText(
                              text: I18n.of(dialogContext).copied_to_clipboard,
                            );
                            Navigator.of(dialogContext).pop();
                          },
                        ),
                        ListTile(
                          title: Text(I18n.of(dialogContext).ban),
                          leading: Icon(Icons.brightness_auto),
                          onTap: () {
                            muteStore.insertBanIllusts(
                              BanIllustIdPersist(
                                illustId: widget.id.toString(),
                                name: illusts.title,
                              ),
                            );
                            Navigator.of(dialogContext).pop();
                          },
                        ),
                        ListTile(
                          title: Text(I18n.of(dialogContext).report),
                          leading: Icon(Icons.report),
                          onTap: () async {
                            if (Platform.isAndroid) {
                              Navigator.of(dialogContext).pop();
                              await Reporter.show(
                                context,
                                () async => await muteStore.insertBanIllusts(
                                  BanIllustIdPersist(
                                    illustId: widget.id.toString(),
                                    name: illusts.title,
                                  ),
                                ),
                              );
                            } else {
                              await showDialog(
                                context: dialogContext,
                                builder: (context) {
                                  return AlertDialog(
                                    title: Text(I18n.of(context).report),
                                    content:
                                        Text(I18n.of(context).report_message),
                                    actions: <Widget>[
                                      TextButton(
                                        child: Text(I18n.of(context).cancel),
                                        onPressed: () {
                                          Navigator.of(context).pop("CANCEL");
                                        },
                                      ),
                                      TextButton(
                                        child: Text(I18n.of(context).ok),
                                        onPressed: () {
                                          Navigator.of(context).pop("OK");
                                        },
                                      ),
                                    ],
                                  );
                                },
                              );
                            }
                          },
                        ),
                        SizedBox(height: 8),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
      transitionBuilder: (context, animation, secondaryAnimation, child) {
        final curved = CurvedAnimation(
          parent: animation,
          curve: Curves.easeOutCubic,
        );
        return FadeTransition(
          opacity: curved,
          child: ScaleTransition(
            scale: Tween<double>(begin: 0.92, end: 1.0).animate(curved),
            alignment: Alignment.topRight,
            child: child,
          ),
        );
      },
    );
  }

  Future<void> _showBookMarkTag() async {
    HapticUtil.heavy();
    final result = await Leader.pushWithScaffold(
      context,
      TagForIllustPage(id: widget.id),
    );
    if (result is Map) {
      LPrinter.d(result);
      String restrict = result['restrict'];
      List<String>? tags = result['tags'];
      if (userSetting.saveAfterStar && (_illustStore.state == 0)) {
        saveStore.saveImage(_illustStore.illusts!);
      }
      bool success = await _illustStore.star(restrict: restrict, tags: tags, force: true);
      if (success && userSetting.followAfterStar) {
        await _illustStore.followAfterStar();
      }
    }
  }

  @override
  bool get wantKeepAlive => false;
}

class TextSelectionFix {
  static TextSelectionControls? buildControls(BuildContext context) {
    TextSelectionControls? controls = null;
    switch (Theme.of(context).platform) {
      case TargetPlatform.android:
      case TargetPlatform.fuchsia:
        controls ??= materialTextSelectionControls;
        break;
      case TargetPlatform.iOS:
        controls ??= cupertinoTextSelectionControls;
        break;
      case TargetPlatform.linux:
      case TargetPlatform.windows:
        controls ??= desktopTextSelectionControls;
        break;
      case TargetPlatform.macOS:
        controls ??= cupertinoDesktopTextSelectionControls;
        break;
    }
    return controls;
  }
}
