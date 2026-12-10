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

import 'dart:io';

import 'package:bot_toast/bot_toast.dart';
import 'package:easy_refresh/easy_refresh.dart';
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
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
import 'package:pixez/translation/manga_reader_translation.dart';
import 'package:pixez/er/lprinter.dart';
import 'package:pixez/i18n.dart';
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
import 'package:pixez/store/mute_store.dart';
import 'package:pixez/store/book_tag_store.dart';
import 'package:pixez/store/save_store.dart';
import 'package:pixez/store/user_setting.dart';
import 'package:pixez_text_processing/pixez_text_processing.dart';
import 'package:share_plus/share_plus.dart';

class IllustLightingPage extends ConsumerWidget {
  final int id;
  final String? heroString;
  final Illusts? illusts;
  final GestureDragEndCallback? onHorizontalDragEnd;

  const IllustLightingPage({
    Key? key,
    required this.id,
    this.heroString,
    this.illusts,
    this.onHorizontalDragEnd,
  }) : super(key: key);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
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
      id: id,
      illusts: illusts,
      heroString: heroString,
      onHorizontalDragEnd: onHorizontalDragEnd,
    );
  }

  Widget _buildRow() {
    return IllustRowPage(
      id: id,
      illusts: illusts,
      heroString: heroString,
      onHorizontalDragEnd: onHorizontalDragEnd,
    );
  }
}

class IllustVerticalPage extends ConsumerStatefulWidget {
  final int id;
  final String? heroString;
  final Illusts? illusts;
  final GestureDragEndCallback? onHorizontalDragEnd;

  const IllustVerticalPage({
    Key? key,
    required this.id,
    this.heroString,
    this.illusts,
    this.onHorizontalDragEnd,
  }) : super(key: key);

  @override
  ConsumerState<IllustVerticalPage> createState() => _IllustVerticalPageState();
}

class _IllustVerticalPageState extends ConsumerState<IllustVerticalPage>
    with AutomaticKeepAliveClientMixin {
  final _translation = MangaDetailTranslation();
  late ScrollController _scrollController;
  late EasyRefreshController _refreshController;
  bool tempView = false;
  final _detailKey = GlobalKey<ScaffoldState>();

  @override
  void initState() {
    _focusNode = FocusNode();
    _refreshController = EasyRefreshController(
      controlFinishLoad: true,
      controlFinishRefresh: true,
    );
    _scrollController = ScrollController();
    super.initState();
    ref.read(illustAboutStoreProvider(widget.id).notifier).controller =
        _refreshController;
    Future.microtask(
      () => ref
          .read(illustStoreProvider(widget.id, widget.illusts).notifier)
          .fetch(),
    );
    supportTranslateCheck();
  }

  @override
  void didUpdateWidget(covariant IllustVerticalPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.illusts != widget.illusts) {
      ref.read(illustAboutStoreProvider(widget.id).notifier).controller =
          _refreshController;
      Future.microtask(
        () => ref
            .read(illustStoreProvider(widget.id, widget.illusts).notifier)
            .fetch(),
      );
      LPrinter.d("state change");
    }
  }

  void _loadAbout() {
    if (!mounted) return;
    final aboutState = ref.read(illustAboutStoreProvider(widget.id));
    final aboutStore = ref.read(illustAboutStoreProvider(widget.id).notifier);
    if (_scrollController.hasClients &&
        aboutState.illusts.isEmpty &&
        !aboutStore.fetching) {
      aboutStore.next();
    }
  }

  Future<void> _autoBookmarkAfterSave(Illusts illust) async {
    final setting = ref.read(userSettingProvider);
    if (!setting.starAfterSave) {
      return;
    }
    final targetProvider = illust.id == widget.id
        ? illustStoreProvider(widget.id, widget.illusts)
        : illustStoreProvider(illust.id, illust);
    if (ref.read(targetProvider).state == 0) {
      await ref
          .read(targetProvider.notifier)
          .star(restrict: setting.defaultPrivateLike ? "private" : "public");
      try {
        final targetIllust = ref
            .read(illustAboutStoreProvider(widget.id))
            .illusts
            .firstWhere((e) => e.id == illust.id);
        targetIllust.isBookmarked = true;
        if (mounted) {
          setState(() {});
        }
      } catch (e) {}
    }
  }

  @override
  void dispose() {
    _translation.dispose();
    _scrollController.dispose();
    _refreshController.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  Widget _buildAppbar(IllustStoreState illustState) {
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
                  if (supportsMangaTranslation(illustState.illusts) &&
                      illustState.errorMessage == null)
                    _translation.button(_scrollController),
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
                            illustState.illusts!,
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
    final illustState = ref.watch(
      illustStoreProvider(widget.id, widget.illusts),
    );
    final aboutState = ref.watch(illustAboutStoreProvider(widget.id));
    final mute = ref.watch(muteStoreProvider);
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
            child: Visibility(
              visible: illustState.errorMessage == null,
              child: FloatingActionButton(
                heroTag: widget.id,
                onPressed: () async {
                  final setting = ref.read(userSettingProvider);
                  final provider = illustStoreProvider(
                    widget.id,
                    widget.illusts,
                  );
                  final store = ref.read(provider.notifier);
                  final state = ref.read(provider);
                  if (setting.saveAfterStar && (state.state == 0)) {
                    ref.read(saveStoreProvider).saveImage(state.illusts!);
                  }
                  // TODO: 添加配置项 开关和过滤器
                  final List<String>? tags;
                  if (setting.autoTagWhenStar) {
                    final filters = [RegExp(r"\d+users入り")];
                    tags = state.illusts!.tags
                        .map((tag) => tag.name)
                        .where(
                          (tag) => !filters.any((regex) => regex.hasMatch(tag)),
                        )
                        .toList();
                  } else {
                    tags = null;
                  }
                  bool success = await store.star(
                    restrict: setting.defaultPrivateLike ? "private" : "public",
                    tags: tags,
                  );
                  if (success && setting.followAfterStar) {
                    bool followSuccess = await store.followAfterStar();
                    if (followSuccess) {
                      BotToast.showText(
                        text:
                            "${state.illusts!.user.name} ${I18n.of(context).followed}",
                      );
                    }
                  }
                },
                child: StarIcon(state: illustState.state),
              ),
            ),
          ),
          body: () {
            final banWidget = banLogic(context, illustState, mute);
            if (banWidget != null) {
              return banWidget;
            }
            return Container(
              child: Stack(
                children: [
                  _buildContent(context, illustState, aboutState),
                  _buildAppbar(illustState),
                ],
              ),
            );
          }(),
        ),
      ),
    );
  }

  Widget? banLogic(
    BuildContext context,
    IllustStoreState illustState,
    MuteState mute,
  ) {
    if (tempView) return null;
    for (var i in mute.banillusts) {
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
    if (illustState.illusts != null) {
      for (var j in mute.banUserIds) {
        if (j.userId == illustState.illusts!.user.id.toString()) {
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
      for (var t in mute.banTags) {
        final tags = illustState.illusts!.tags;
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

  Widget _buildContent(
    BuildContext context,
    IllustStoreState illustState,
    IllustAboutState aboutState,
  ) {
    if (illustState.errorMessage != null)
      return _buildErrorContent(context, illustState);
    final data = illustState.illusts;
    if (data == null)
      return Container(
        child: Center(
          child: CircularProgressIndicator(
            color: Theme.of(context).colorScheme.secondary,
          ),
        ),
      );
    final userSetting = ref.watch(userSettingProvider);
    return EasyRefresh(
      controller: _refreshController,
      header: PixezDefault.header(context),
      footer: PixezDefault.footer(context),
      onLoad: () {
        ref.read(illustAboutStoreProvider(widget.id).notifier).next();
      },
      child: CustomScrollView(
        controller: _scrollController,
        slivers: [
          if (userSetting.isBangs || ((data.width / data.height) > 5))
            SliverToBoxAdapter(
              child: Container(height: MediaQuery.of(context).padding.top),
            ),
          ..._buildPhotoList(data, illustState),
          SliverToBoxAdapter(child: SizedBox.shrink(key: _detailKey)),
          SliverToBoxAdapter(
            child: IllustDetailContent(
              illusts: data,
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
              final list = aboutState.illusts;
              return InkWell(
                onTap: () {
                  HapticUtil.selectionClick();
                  Leader.push(
                    context,
                    PictureListPage(
                      illustsList: list,
                      illusts: list[index],
                      lightingStoreTag: null,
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
                          content: Text(list[index].title),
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
                  final illust = list[index];
                  ref.read(saveStoreProvider).saveImage(illust);
                  await _autoBookmarkAfterSave(illust);
                },
                child: PixivImage(
                  list[index].imageUrls.squareMedium,
                  enableMemoryCache: false,
                ),
              );
            }, childCount: aboutState.illusts.length),
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3,
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _buildPhotoList(Illusts data, IllustStoreState illustState) {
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
                        PhotoZoomPage(index: 0, illusts: data),
                      );
                    },
                    child: _translation.image(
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
                                  ? ref.read(userSettingProvider).mangaQuality
                                  : ref
                                        .read(userSettingProvider)
                                        .pictureQuality,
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
                        PhotoZoomPage(index: index, illusts: data),
                      );
                    },
                    child: _translation.image(
                      data,
                      index,
                      _buildIllustsItem(index, data, height),
                    ),
                  );
                }, childCount: data.metaPages.length),
              ),
    ];
  }

  Center _buildErrorContent(
    BuildContext context,
    IllustStoreState illustState,
  ) {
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
          Text('${illustState.errorMessage}', maxLines: 5),
          ElevatedButton(
            onPressed: () {
              ref
                  .read(illustStoreProvider(widget.id, widget.illusts).notifier)
                  .fetch();
            },
            child: Text(I18n.of(context).refresh),
          ),
        ],
      ),
    );
  }

  Widget _buildIllustsItem(int index, Illusts illust, double height) {
    final userSetting = ref.watch(userSettingProvider);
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
                  style: Theme.of(context).textTheme.bodyLarge!
                      .copyWith(color: Theme.of(context).colorScheme.primary),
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
          ref
              .read(muteStoreProvider.notifier)
              .insertBanTag(
                BanTagPersist(
                  name: f.name,
                  translateName: f.translatedName ?? "",
                ),
              );
        }
        break;
      case 1:
        {
          ref.read(bookTagStoreProvider.notifier).bookTag(f.name);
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
                    style: Theme.of(context).textTheme.titleSmall!
                        .copyWith(fontSize: 12),
                  ),
                  if (f.translatedName != null)
                    TextSpan(
                      text: "${f.translatedName}",
                      style: Theme.of(context).textTheme.titleSmall!
                          .copyWith(fontSize: 12),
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

  Widget _buildNameAvatar(
    BuildContext context,
    Illusts illust,
    IllustStoreState illustState,
  ) {
    // Same key as UsersPage uses so follow state stays in sync across pages.
    final userProvider = userStoreProvider(illust.user.id, null);
    final userState = ref.watch(userProvider);
    Future.delayed(Duration(seconds: 2), () {
      _loadAbout();
    });
    return InkWell(
      onTap: () async {
        await _push2UserPage(context, illust, userProvider);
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
                      heroTag: this.hashCode.toString(),
                    ),
                  );
                  illustState.illusts?.user.isFollowed = ref
                      .read(userProvider)
                      .isFollow;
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
                          color: Theme.of(context).textTheme.bodySmall!.color,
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
            followed: userState.isFollow || (illust.user.isFollowed ?? false),
            onPressed: () async {
              await ref.read(userProvider.notifier).follow();
              _syncFollow(illustState, userProvider);
            },
            onConfirm: (follow, restrict) {
              ref
                  .read(userProvider.notifier)
                  .followWithRestrict(follow, restrict);
              _syncFollow(illustState, userProvider);
            },
          ),
          SizedBox(width: 12),
        ],
      ),
    );
  }

  void _syncFollow(
    IllustStoreState illustState,
    UserStoreProvider userProvider,
  ) {
    illustState.illusts?.user.isFollowed = ref.read(userProvider).isFollow;
  }

  Future<void> _push2UserPage(
    BuildContext context,
    Illusts illust,
    UserStoreProvider userProvider,
  ) async {
    await Leader.push(
      context,
      UsersPage(id: illust.user.id, heroTag: this.hashCode.toString()),
    );
    illust.user.isFollowed = ref.read(userProvider).isFollow;
  }

  Future<void> _pressSave(Illusts illust, int index) async {
    HapticUtil.heavy();
    final setting = ref.read(userSettingProvider);
    if (setting.illustDetailSaveSkipLongPress) {
      ref.read(saveStoreProvider).saveImage(illust, index: index);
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
                  ref.read(saveStoreProvider).saveImage(illust, index: index);
                  await _autoBookmarkAfterSave(illust);
                },
                onLongPress: () async {
                  Navigator.of(context).pop();
                  ref.read(saveStoreProvider).saveImage(illust, index: index);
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
                        final setting = ref.read(userSettingProvider);
                        final provider = illustStoreProvider(
                          widget.id,
                          widget.illusts,
                        );
                        if (setting.starAfterSave &&
                            (ref.read(provider).state == 0)) {
                          bool success = await ref
                              .read(provider.notifier)
                              .star(
                                restrict: setting.defaultPrivateLike
                                    ? "private"
                                    : "public",
                              );
                          if (success && setting.followAfterStar) {
                            await ref.read(provider.notifier).followAfterStar();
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
          ref.read(saveStoreProvider).saveChoiceImage(illust, indexs);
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
        final width = (MediaQuery.sizeOf(dialogContext).width - 24).clamp(
          0.0,
          320.0,
        );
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
                        _buildNameAvatar(
                          dialogContext,
                          illusts,
                          ref.read(
                            illustStoreProvider(widget.id, widget.illusts),
                          ),
                        ),
                        if (illusts.metaPages.isNotEmpty)
                          ListTile(
                            title: Text(
                              I18n.of(dialogContext).muti_choice_save,
                            ),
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
                            final str = ref
                                .read(userSettingProvider.notifier)
                                .illustToShareInfoText(illusts);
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
                            ref
                                .read(muteStoreProvider.notifier)
                                .insertBanIllusts(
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
                                () async => await ref
                                    .read(muteStoreProvider.notifier)
                                    .insertBanIllusts(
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
                                    content: Text(
                                      I18n.of(context).report_message,
                                    ),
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
      final setting = ref.read(userSettingProvider);
      final provider = illustStoreProvider(widget.id, widget.illusts);
      final state = ref.read(provider);
      if (setting.saveAfterStar && (state.state == 0)) {
        ref.read(saveStoreProvider).saveImage(state.illusts!);
      }
      bool success = await ref
          .read(provider.notifier)
          .star(restrict: restrict, tags: tags, force: true);
      if (success && setting.followAfterStar) {
        await ref.read(provider.notifier).followAfterStar();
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
