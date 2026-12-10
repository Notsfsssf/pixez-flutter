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

import 'package:bot_toast/bot_toast.dart';
import 'package:easy_refresh/easy_refresh.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:pixez/component/ban_page.dart';
import 'package:pixez/component/common_back_area.dart';
import 'package:pixez/component/null_hero.dart';
import 'package:pixez/component/painter_avatar.dart';
import 'package:pixez/component/pixiv_image.dart';
import 'package:pixez/component/star_icon.dart';
import 'package:pixez/er/leader.dart';
import 'package:pixez/translation/manga_reader_translation.dart';
import 'package:pixez/er/lprinter.dart';
import 'package:pixez/exts.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/models/ban_illust_id.dart';
import 'package:pixez/models/ban_tag.dart';
import 'package:pixez/models/illust.dart';
import 'package:pixez/page/picture/illust_about_store.dart';
import 'package:pixez/page/picture/illust_detail_content.dart';
import 'package:pixez/page/picture/illust_store.dart';
import 'package:pixez/page/picture/picture_list_page.dart';
import 'package:pixez/page/picture/tag_for_illust_page.dart';
import 'package:pixez/page/picture/ugoira_loader.dart';
import 'package:pixez/page/search/result_page.dart';
import 'package:pixez/page/user/user_store.dart';
import 'package:pixez/page/user/users_page.dart';
import 'package:pixez/page/zoom/photo_zoom_page.dart';
import 'package:pixez/store/book_tag_store.dart';
import 'package:pixez/store/mute_store.dart';
import 'package:pixez/store/save_store.dart';
import 'package:pixez/store/user_setting.dart';
import 'package:pixez/utils/haptic_util.dart';
import 'package:share_plus/share_plus.dart';

class IllustRowPage extends ConsumerStatefulWidget {
  final int id;
  final String? heroString;
  final Illusts? illusts;
  final GestureDragEndCallback? onHorizontalDragEnd;

  const IllustRowPage({
    Key? key,
    required this.id,
    this.heroString,
    this.illusts,
    this.onHorizontalDragEnd,
  }) : super(key: key);

  @override
  ConsumerState<IllustRowPage> createState() => _IllustRowPageState();
}

class _IllustRowPageState extends ConsumerState<IllustRowPage>
    with AutomaticKeepAliveClientMixin {
  final _translation = MangaDetailTranslation();
  late ScrollController _scrollController;
  late EasyRefreshController _refreshController;
  bool tempView = false;

  @override
  void initState() {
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
  }

  @override
  void didUpdateWidget(covariant IllustRowPage oldWidget) {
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
    _imageScroll.dispose();
    _translation.dispose();
    _scrollController.dispose();
    _refreshController.dispose();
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
                    _translation.button(_imageScroll),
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

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final illustState = ref.watch(
      illustStoreProvider(widget.id, widget.illusts),
    );
    final aboutState = ref.watch(illustAboutStoreProvider(widget.id));
    final mute = ref.watch(muteStoreProvider);
    return Scaffold(
      extendBody: true,
      extendBodyBehindAppBar: true,
      floatingActionButton: GestureDetector(
        onLongPress: () {
          _showBookMarkTag();
        },
        onHorizontalDragEnd: (details) {
          if (widget.onHorizontalDragEnd != null) {
            widget.onHorizontalDragEnd!(details);
          }
        },
        child: Visibility(
          visible: illustState.errorMessage == null,
          child: FloatingActionButton(
            heroTag: widget.id,
            backgroundColor: Colors.white,
            onPressed: () async {
              final setting = ref.read(userSettingProvider);
              final provider = illustStoreProvider(widget.id, widget.illusts);
              final store = ref.read(provider.notifier);
              final state = ref.read(provider);
              if (setting.saveAfterStar && (state.state == 0)) {
                ref.read(saveStoreProvider).saveImage(state.illusts!);
              }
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
        if (!tempView)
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
        if (!tempView && illustState.illusts != null) {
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
            for (var t1 in illustState.illusts!.tags) {
              if (t.name == t1.name)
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
        return Container(
          child: Stack(
            children: [
              _buildContent(context, illustState, aboutState),
              _buildAppbar(illustState),
            ],
          ),
        );
      }(),
    );
  }

  Widget colorText(String text, BuildContext context) => SelectionArea(
    child: Text(
      text,
      style: TextStyle(color: Theme.of(context).colorScheme.secondary),
    ),
  );

  final _imageScroll = ScrollController();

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
    var expectWidth =
        MediaQuery.of(context).size.width * 0.7 + userSetting.dragStartX;
    var leftWidth = MediaQuery.of(context).size.width - expectWidth;
    final atLeastWidth = 320.0;
    if (leftWidth < atLeastWidth) {
      leftWidth = atLeastWidth;
      expectWidth = MediaQuery.of(context).size.width - leftWidth;
    }
    final radio = (data.height.toDouble() / data.width);
    final screenHeight = MediaQuery.of(context).size.height;
    final height = (radio * expectWidth);
    final centerType = height <= screenHeight;
    final dividerWidth = 28.0;
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onTap: () {
        FocusManager.instance.primaryFocus?.unfocus();
      },
      child: Container(
        child: Stack(
          children: [
            Row(
              children: [
                Container(
                  width: expectWidth,
                  child: CustomScrollView(
                    controller: _imageScroll,
                    slivers: [
                      ..._buildPhotoList(data, centerType, height),
                      SliverToBoxAdapter(
                        child: Container(
                          height: MediaQuery.of(context).padding.bottom,
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: Container(
                    color: Theme.of(context).cardColor,
                    child: EasyRefresh(
                      controller: _refreshController,
                      onLoad: () {
                        ref
                            .read(illustAboutStoreProvider(widget.id).notifier)
                            .next();
                      },
                      child: CustomScrollView(
                        controller: _scrollController,
                        slivers: [
                          SliverToBoxAdapter(
                            child: Container(
                              height: MediaQuery.of(context).padding.top,
                            ),
                          ),
                          SliverToBoxAdapter(
                            child: IllustDetailContent(
                              illusts: data,
                              loadAbout: () {
                                _loadAbout();
                              },
                            ),
                          ),
                          _buildRecom(aboutState),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
            Row(
              children: [
                Container(width: expectWidth - (dividerWidth * 0.5)),
                GestureDetector(
                  onTap: () {},
                  onHorizontalDragUpdate: (details) {
                    ref
                        .read(userSettingProvider.notifier)
                        .setDragStartX(details.localPosition.dx);
                  },
                  behavior: HitTestBehavior.translucent,
                  child: Container(width: dividerWidth),
                ),
                Spacer(),
              ],
            ),
          ],
        ),
      ),
    );
  }

  SliverGrid _buildRecom(IllustAboutState aboutState) {
    return SliverGrid(
      delegate: SliverChildBuilderDelegate((BuildContext context, int index) {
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
    );
  }

  List<Widget> _buildPhotoList(Illusts data, bool centerType, double height) {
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
            ? (centerType
                  ? SliverFillRemaining(child: _buildPicture(data, height))
                  : SliverList(
                      delegate: SliverChildBuilderDelegate((context, index) {
                        return _buildPicture(data, height);
                      }, childCount: 1),
                    ))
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

  Widget _buildPicture(Illusts data, double height) {
    return Center(
      child: Builder(
        builder: (BuildContext context) {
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
              Leader.push(context, PhotoZoomPage(index: 0, illusts: data));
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
        },
      ),
    );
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
            width: MediaQuery.of(context).size.width,
            fade: false,
          ),
          tag: widget.heroString,
        );
      return PixivImage(
        url,
        fade: false,
        width: MediaQuery.of(context).size.width,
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
                  ),
                  tag: widget.heroString,
                )
              : NullHero(
                  child: PixivImage(
                    illust.metaPages[index].imageUrls!.medium,
                    fade: false,
                  ),
                  tag: widget.heroString,
                ))
        : PixivImage(
            illust.illustDetailImageUrl(index),
            fade: false,
            placeWidget: Container(
              height: 150,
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
          title: Text(f.name),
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
      child: RichText(
        textAlign: TextAlign.center,
        text: TextSpan(
          text: "#${f.name}",
          children: [
            TextSpan(text: " ", style: Theme.of(context).textTheme.bodySmall),
            TextSpan(
              text: "${f.translatedName ?? "~"}",
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
          style: Theme.of(context).textTheme.bodySmall!
              .copyWith(color: Theme.of(context).colorScheme.secondary),
        ),
      ),
    );
  }

  Widget _buildNameAvatar(BuildContext context, Illusts illust) {
    // Same key as UsersPage uses so follow state stays in sync across pages.
    final userProvider = userStoreProvider(illust.user.id, null);
    final userState = ref.watch(userProvider);
    Future.delayed(Duration(seconds: 2), () {
      _loadAbout();
    });
    return Row(
      mainAxisAlignment: MainAxisAlignment.start,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: <Widget>[
        Padding(
          child: GestureDetector(
            onLongPress: () {
              ref.read(userProvider.notifier).follow();
            },
            child: Container(
              height: 70,
              width: 70,
              child: Stack(
                children: <Widget>[
                  Center(
                    child: SizedBox(
                      height: 70,
                      width: 70,
                      child: Container(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color:
                              (userState.isFollow ||
                                  (illust.user.isFollowed ?? false))
                              ? Colors.yellow
                              : Theme.of(context).colorScheme.secondary,
                        ),
                      ),
                    ),
                  ),
                  Center(
                    child: Hero(
                      tag:
                          illust.user.profileImageUrls.medium +
                          this.hashCode.toString(),
                      child: PainterAvatar(
                        url: illust.user.profileImageUrls.medium,
                        id: illust.user.id,
                        onTap: () async {
                          await Leader.push(
                            context,
                            UsersPage(
                              id: illust.user.id,
                              heroTag: this.hashCode.toString(),
                            ),
                          );
                          illust.user.isFollowed = ref
                              .read(userProvider)
                              .isFollow;
                        },
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          padding: EdgeInsets.all(8.0),
        ),
        Expanded(
          child: Padding(
            padding: EdgeInsets.all(8.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.start,
              children: <Widget>[
                SelectionArea(
                  child: Text(
                    illust.title,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.secondary,
                    ),
                  ),
                ),
                Container(height: 4.0),
                Hero(
                  tag: illust.user.name + this.hashCode.toString(),
                  child: SelectionArea(
                    child: Text(
                      illust.user.name,
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ),
                ),
                Text(
                  illust.createDate.toShortTime(),
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
        ),
      ],
    );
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
                  await _autoBookmarkAfterSave(illust);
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
                      onTap: () {
                        Navigator.of(context).pop("OK");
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
                        _buildNameAvatar(dialogContext, illusts),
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
                            final link =
                                "https://www.pixiv.net/artworks/${widget.id}";
                            SharePlus.instance.share(
                              ShareParams(
                                text: link,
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
      ref
          .read(illustStoreProvider(widget.id, widget.illusts).notifier)
          .star(restrict: restrict, tags: tags, force: true);
    }
  }

  @override
  bool get wantKeepAlive => false;
}
