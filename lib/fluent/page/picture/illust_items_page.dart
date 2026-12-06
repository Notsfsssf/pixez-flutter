import 'package:bot_toast/bot_toast.dart';
import 'package:easy_refresh/easy_refresh.dart';
import 'package:fluent_ui/fluent_ui.dart';
import 'package:flutter/services.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:pixez/clipboard_plugin.dart';
import 'package:pixez/fluent/component/ban_page.dart';
import 'package:pixez/fluent/component/context_menu.dart';
import 'package:pixez/fluent/component/painter_avatar.dart';
import 'package:pixez/fluent/component/pixiv_image.dart';
import 'package:pixez/fluent/component/selectable_html.dart';
import 'package:pixez/component/null_hero.dart';
import 'package:pixez/component/star_icon.dart';
import 'package:pixez/er/leader.dart';
import 'package:pixez/er/lprinter.dart';
import 'package:pixez/exts.dart';
import 'package:pixez/utils.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/models/ban_illust_id.dart';
import 'package:pixez/models/illust.dart';
import 'package:pixez/fluent/page/comment/comment_page.dart';
import 'package:pixez/fluent/page/picture/picture_list_page.dart';
import 'package:pixez/fluent/page/picture/row_card.dart';
import 'package:pixez/fluent/page/picture/tag_for_illust_page.dart';
import 'package:pixez/fluent/page/picture/ugoira_loader.dart';
import 'package:pixez/fluent/page/user/users_page.dart';
import 'package:pixez/fluent/page/zoom/photo_zoom_page.dart';
import 'package:pixez/page/picture/illust_about_store.dart';
import 'package:pixez/page/picture/illust_store.dart';
import 'package:pixez/page/user/user_store.dart';
import 'package:pixez/store/mute_store.dart';
import 'package:pixez/store/save_store.dart';
import 'package:pixez/store/user_setting.dart';
import 'package:pixez/utils/haptic_util.dart';
import 'package:share_plus/share_plus.dart';

abstract class IllustItemsPage extends ConsumerStatefulWidget {
  final int id;
  final String? heroString;
  final Illusts? illusts;

  const IllustItemsPage({
    Key? key,
    required this.id,
    this.heroString,
    this.illusts,
  }) : super(key: key);
}

abstract class IllustItemsPageState extends ConsumerState<IllustItemsPage>
    with AutomaticKeepAliveClientMixin {
  final EasyRefreshController refreshController = EasyRefreshController(
    controlFinishLoad: true,
    controlFinishRefresh: true,
  );
  final ScrollController scrollController = ScrollController();
  bool tempView = false;

  IllustStoreState get illustStore =>
      ref.watch(illustStoreProvider(widget.id, widget.illusts));

  IllustAboutState get aboutStore =>
      ref.watch(illustAboutStoreProvider(widget.id));

  void fetchIllust() {
    Future.microtask(
      () => ref
          .read(illustStoreProvider(widget.id, widget.illusts).notifier)
          .fetch(),
    );
  }

  @override
  void initState() {
    super.initState();
    ref.read(illustAboutStoreProvider(widget.id).notifier).controller =
        refreshController;
    initializeScrollController(
      scrollController,
      () => ref.read(illustAboutStoreProvider(widget.id).notifier).next(),
    );
    fetchIllust();
  }

  @override
  void didUpdateWidget(covariant IllustItemsPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.illusts != widget.illusts) {
      ref.read(illustAboutStoreProvider(widget.id).notifier).controller =
          refreshController;
      fetchIllust();
      LPrinter.d("state change");
    }
  }

  void _loadAbout() {
    if (mounted &&
        scrollController.hasClients &&
        scrollController.offset + 180 >=
            scrollController.position.maxScrollExtent &&
        ref.read(illustAboutStoreProvider(widget.id)).illusts.isEmpty) {
      ref.read(illustAboutStoreProvider(widget.id).notifier).next();
    }
  }

  @override
  void dispose() {
    scrollController.dispose();
    refreshController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final illustState = illustStore;
    final mute = ref.watch(muteStoreProvider);
    return ScaffoldPage(
      content: () {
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
        return Stack(
          alignment: AlignmentDirectional.bottomEnd,
          children: [
            buildContent(context, illustState.illusts),
            Container(
              margin: EdgeInsets.only(right: 8.0, bottom: 8.0),
              child: ContextMenu(
                child: ButtonTheme(
                  child: IconButton(
                    icon: StarIcon(state: illustState.state),
                    onPressed: star,
                  ),
                  data: ButtonThemeData(
                    iconButtonStyle: ButtonStyle(
                      backgroundColor: WidgetStateProperty.all(
                        FluentTheme.of(context).inactiveBackgroundColor,
                      ),
                      shadowColor: WidgetStateProperty.all(
                        FluentTheme.of(context).shadowColor,
                      ),
                      shape: WidgetStateProperty.all(CircleBorder()),
                    ),
                  ),
                ),
                items: [
                  MenuFlyoutItem(
                    text: Text(I18n.of(context).favorited_tag),
                    onPressed: () async {
                      await showBookMarkTag();
                    },
                  ),
                ],
              ),
            ),
          ],
        );
      }(),
    );
  }

  Widget colorText(String text, BuildContext context) => Container(
    child: Text(
      text,
      style: TextStyle(color: FluentTheme.of(context).accentColor),
    ),
  );

  Widget buildContent(BuildContext context, Illusts? data);

  SliverGrid buildRecom() {
    final list = aboutStore.illusts;
    return SliverGrid(
      delegate: SliverChildBuilderDelegate((BuildContext context, int index) {
        return MoreItem(index, list, _pressSave);
      }, childCount: list.length),
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
      ),
    );
  }

  List<Widget> buildPhotoList(Illusts data, bool centerType, double height) {
    return [
      if (data.type == "ugoira")
        SliverFillRemaining(
          child: Center(
            child: NullHero(
              tag: widget.heroString,
              child: UgoiraLoader(id: widget.id, illusts: data),
            ),
          ),
        ),
      if (data.type != "ugoira")
        data.pageCount == 1
            ? (centerType
                  ? SliverFillRemaining(child: buildPicture(data, height))
                  : SliverList(
                      delegate: SliverChildBuilderDelegate((context, index) {
                        return buildPicture(data, height);
                      }, childCount: 1),
                    ))
            : SliverList(
                delegate: SliverChildBuilderDelegate((
                  BuildContext context,
                  int index,
                ) {
                  return IllustItem(
                    index,
                    data,
                    widget,
                    icon: buildIllustsItem(index, data, height),
                    onMultiSavePressed: () async {
                      await showMutiChoiceDialog(data, context);
                    },
                    save: _pressSave,
                  );
                }, childCount: data.metaPages.length),
              ),
    ];
  }

  Widget buildPicture(Illusts data, double height) {
    return Center(
      child: Builder(
        builder: (BuildContext context) {
          String url = data.illustDetailUrl;
          if (data.type == "manga") {
            url = data.managaDetailUrl;
          }

          return LayoutBuilder(
            builder: (context, constraints) => IllustItem(
              0,
              data,
              widget,
              icon: NullHero(
                tag: widget.heroString,
                child: PixivImage(
                  url,
                  fade: false,
                  width: constraints.maxWidth,
                  height: height,
                  placeWidget: (url != data.imageUrls.medium)
                      ? PixivImage(
                          data.imageUrls.medium,
                          fade: false,
                          width: constraints.maxWidth,
                          height: height,
                        )
                      : null,
                ),
              ),
              onMultiSavePressed: () async {
                await showMutiChoiceDialog(data, context);
              },
              save: _pressSave,
            ),
          );
        },
      ),
    );
  }

  Center buildErrorContent(BuildContext context) {
    return Center(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        mainAxisAlignment: MainAxisAlignment.center,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.all(8.0),
            child: Text(':(', style: FluentTheme.of(context).typography.title),
          ),
          Text('${illustStore.errorMessage}', maxLines: 5),
          FilledButton(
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

  Widget buildIllustsItem(int index, Illusts illust, double height) {
    final userSetting = ref.watch(userSettingProvider);
    if (illust.type == "manga") {
      String url = illust.managaDetailImageUrl(index);
      if (index == 0)
        return LayoutBuilder(
          builder: (context, constraints) => NullHero(
            child: PixivImage(
              url,
              placeWidget: PixivImage(
                illust.metaPages[index].imageUrls!.medium,
                width: constraints.maxWidth,
                fade: false,
              ),
              width: constraints.maxWidth,
              fade: false,
            ),
            tag: widget.heroString,
          ),
        );
      return LayoutBuilder(
        builder: (context, constraints) => PixivImage(
          url,
          fade: false,
          width: constraints.maxWidth,
          placeWidget: Container(
            height: height,
            child: Center(
              child: Text(
                '$index',
                style: FluentTheme.of(context).typography.title,
              ),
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
                    illust.illustDetailImageUrl(index),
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
                  style: FluentTheme.of(context).typography.title,
                ),
              ),
            ),
          );
  }

  Widget buildRow(BuildContext context, Tags f) {
    return RowCard(f);
  }

  Widget buildNameAvatar(BuildContext context, Illusts illust) {
    // Same key as UsersPage uses so follow state stays in sync across pages.
    final userProvider = userStoreProvider(illust.user.id, null);
    final userState = ref.watch(userProvider);
    Future.delayed(Duration(seconds: 2), () {
      _loadAbout();
    });
    return ContextMenu(
      child: Row(
        mainAxisAlignment: MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: <Widget>[
          Padding(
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
                              : FluentTheme.of(context).accentColor,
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
                            icon: Icon(FluentIcons.account_browser),
                            title: Text(
                              I18n.of(context).painter_id + '${illust.user.id}',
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
            padding: EdgeInsets.all(8.0),
          ),
          Expanded(
            child: Padding(
              padding: EdgeInsets.all(8.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.start,
                children: <Widget>[
                  Text(
                    illust.title,
                    style: TextStyle(
                      color: FluentTheme.of(context).accentColor,
                    ),
                  ),
                  Container(height: 4.0),
                  Hero(
                    tag: illust.user.name + this.hashCode.toString(),
                    child: Text(
                      illust.user.name,
                      style: FluentTheme.of(context).typography.body,
                    ),
                  ),
                  Text(
                    illust.createDate.toShortTime(),
                    style: FluentTheme.of(context).typography.caption,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
      items: [
        MenuFlyoutItem(
          text: Text(I18n.of(context).follow),
          onPressed: () async {
            await ref.read(userProvider.notifier).follow();
            illust.user.isFollowed = ref.read(userProvider).isFollow;
          },
        ),
      ],
    );
  }

  Future showMutiChoiceDialog(Illusts illust, BuildContext context) async {
    List<bool> indexs = [];
    bool allOn = false;
    for (int i = 0; i < illust.metaPages.length; i++) {
      indexs.add(false);
    }
    await showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return ContentDialog(
              title: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    I18n.of(context).muti_choice_save,
                    style: FluentTheme.of(context).typography.title
                        ?.copyWith(color: FluentTheme.of(context).accentColor),
                  ),
                  Text(illust.title),
                ],
              ),
              content: SafeArea(
                child: LayoutBuilder(
                  builder: (context, constraints) => SizedBox(
                    height: constraints.maxHeight > 500
                        ? constraints.maxHeight * 0.5
                        : constraints.maxHeight,
                    child: Column(
                      children: [
                        Expanded(
                          child: GridView.builder(
                            itemBuilder: (context, index) {
                              final data = illust.metaPages[index];
                              return Container(
                                child: Padding(
                                  padding: const EdgeInsets.all(8.0),
                                  child: buildMultiChoiceItem(
                                    data,
                                    index,
                                    indexs,
                                    illust,
                                    onChanged: (value) {
                                      setDialogState(() {
                                        indexs[index] = value ?? false;
                                      });
                                    },
                                  ),
                                ),
                              );
                            },
                            itemCount: illust.metaPages.length,
                            gridDelegate:
                                SliverGridDelegateWithFixedCrossAxisCount(
                                  crossAxisCount: 2,
                                ),
                          ),
                        ),
                        Checkbox(
                          checked: allOn,
                          content: Text(I18n.of(context).all),
                          onChanged: (value) {
                            allOn = value ?? false;
                            for (var i = 0; i < indexs.length; i++) {
                              indexs[i] = allOn;
                            }
                            setDialogState(() {});
                          },
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              actions: [
                FilledButton(
                  child: Text(I18n.of(context).save),
                  onPressed: () {
                    final setting = ref.read(userSettingProvider);
                    final provider = illustStoreProvider(
                      widget.id,
                      widget.illusts,
                    );
                    if (setting.starAfterSave &&
                        (ref.read(provider).state == 0)) {
                      ref
                          .read(provider.notifier)
                          .star(
                            restrict: setting.defaultPrivateLike
                                ? "private"
                                : "public",
                          );
                    }
                    ref.read(saveStoreProvider).saveChoiceImage(illust, indexs);
                    Navigator.of(context).pop();
                  },
                ),
                Button(
                  child: Text(I18n.of(context).cancel),
                  onPressed: () {
                    Navigator.of(context).pop();
                  },
                ),
              ],
            );
          },
        );
      },
    );
  }

  Widget buildMultiChoiceItem(
    MetaPages data,
    int index,
    List<bool> indexs,
    Illusts illust, {
    required void Function(bool?) onChanged,
  }) {
    return IconButton(
      onPressed: () => onChanged(!indexs[index]),
      icon: Stack(
        children: [
          PixivImage(
            data.imageUrls!.squareMedium,
            placeWidget: Container(
              child: Center(child: Text(index.toString())),
            ),
          ),
          Align(
            alignment: Alignment.bottomRight,
            child: Checkbox(checked: indexs[index], onChanged: onChanged),
          ),
        ],
      ),
    );
  }

  Future<void> showBookMarkTag() async {
    final result = await showDialog(
      context: context,
      builder: (context) => TagForIllustPage(id: widget.id),
    );
    if (result is Map) {
      LPrinter.d(result);
      String restrict = result['restrict'];
      List<String>? tags = result['tags'];
      final setting = ref.read(userSettingProvider);
      final provider = illustStoreProvider(widget.id, widget.illusts);
      if (setting.saveAfterStar && (ref.read(provider).state == 0)) {
        ref.read(saveStoreProvider).saveImage(ref.read(provider).illusts!);
      }
      ref
          .read(provider.notifier)
          .star(restrict: restrict, tags: tags, force: true);
    }
  }

  List<Widget> buildDetail(BuildContext context, Illusts data) {
    return [
      SliverToBoxAdapter(child: buildNameAvatar(context, data)),
      SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.all(8.0),
          child: Column(
            children: <Widget>[
              Row(
                mainAxisAlignment: MainAxisAlignment.start,
                children: <Widget>[
                  SelectionContainer.disabled(
                    child: Text(I18n.of(context).illust_id),
                  ),
                  Container(width: 10.0),
                  colorText(data.id.toString(), context),
                  Container(width: 20.0),
                  SelectionContainer.disabled(
                    child: Text(I18n.of(context).pixel),
                  ),
                  Container(width: 10.0),
                  colorText("${data.width}x${data.height}", context),
                ],
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.start,
                children: <Widget>[
                  SelectionContainer.disabled(
                    child: Text(I18n.of(context).total_view),
                  ),
                  Container(width: 10.0),
                  colorText(data.totalView.toString(), context),
                  Container(width: 20.0),
                  SelectionContainer.disabled(
                    child: Text(I18n.of(context).total_bookmark),
                  ),
                  Container(width: 10.0),
                  colorText("${data.totalBookmarks}", context),
                ],
              ),
            ],
          ),
        ),
      ),
      SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.all(8.0),
          child: Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 2,
            runSpacing: 0,
            children: [
              if (data.illustAIType == 2)
                Text(
                  "${I18n.of(context).ai_generated}",
                  style: FluentTheme.of(context).typography.caption!
                      .copyWith(color: FluentTheme.of(context).accentColor),
                ),
              for (var f in data.tags) buildRow(context, f),
            ],
          ),
        ),
      ),
      SliverToBoxAdapter(
        child: Card(
          child: SelectionArea(
            child: Padding(
              padding: const EdgeInsets.all(8.0),
              child: SelectableHtml(
                data: data.caption.isEmpty ? "~" : data.caption,
              ),
            ),
          ),
        ),
      ),
      SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.all(8.0),
          child: SelectionContainer.disabled(
            child: HyperlinkButton(
              child: Text(
                I18n.of(context).view_comment,
                textAlign: TextAlign.center,
                style: FluentTheme.of(context).typography.body!,
              ),
              onPressed: () {
                Leader.push(
                  context,
                  CommentPage(id: data.id),
                  icon: Icon(FluentIcons.comment),
                  title: Text(I18n.of(context).view_comment),
                );
              },
            ),
          ),
        ),
      ),
      SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.all(8.0),
          child: Text(I18n.of(context).about_picture),
        ),
      ),
      buildRecom(),
    ];
  }

  Future<void> star() async {
    final userSetting = ref.read(userSettingProvider);
    final provider = illustStoreProvider(widget.id, widget.illusts);
    final illustState = ref.read(provider);
    if (userSetting.saveAfterStar && (illustState.state == 0)) {
      ref.read(saveStoreProvider).saveImage(illustState.illusts!);
    }
    // TODO: 添加配置项 开关和过滤器
    final List<String>? tags;
    if (userSetting.autoTagWhenStar) {
      final filters = [RegExp(r"\d+users入り")];
      tags = illustState.illusts?.tags
          .map((tag) => tag.name)
          .where((tag) => !filters.any((regex) => regex.hasMatch(tag)))
          .toList();
    } else {
      tags = null;
    }
    bool success = await ref
        .read(provider.notifier)
        .star(
          restrict: userSetting.defaultPrivateLike ? "private" : "public",
          tags: tags,
        );
    if (success && userSetting.followAfterStar) {
      bool followSuccess = await ref.read(provider.notifier).followAfterStar();
      if (followSuccess) {
        BotToast.showText(
          text:
              "${illustState.illusts!.user.name} ${I18n.of(context).followed}",
        );
      }
    }
  }

  Future<void> _pressSave(Illusts illust, int index) async {
    HapticUtil.heavy();
    ref.read(saveStoreProvider).saveImage(illust, index: index);
    final setting = ref.read(userSettingProvider);
    final provider = illustStoreProvider(widget.id, widget.illusts);
    if (setting.starAfterSave && (ref.read(provider).state == 0)) {
      ref
          .read(provider.notifier)
          .star(restrict: setting.defaultPrivateLike ? "private" : "public");
    }
    return;
  }

  @override
  bool get wantKeepAlive => false;
}

class IllustItem extends ConsumerWidget {
  final int index;
  final Illusts data;
  final IllustItemsPage widget;
  final Widget icon;
  final Future Function() onMultiSavePressed;
  final Future Function(Illusts illust, int index) save;

  IllustItem(
    this.index,
    this.data,
    this.widget, {
    required this.icon,
    required this.onMultiSavePressed,
    required this.save,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ContextMenu(
      child: IconButton(
        onPressed: () {
          Leader.push(
            context,
            PhotoZoomPage(index: index, illusts: data),
            icon: Icon(FluentIcons.picture),
            title: Text(I18n.of(context).illust_id + ': ${data.id}'),
          );
        },
        icon: icon,
      ),
      items: [
        if (data.metaPages.isNotEmpty)
          MenuFlyoutItem(
            text: Text(I18n.of(context).muti_choice_save),
            leading: Icon(FluentIcons.save),
            onPressed: () async {
              await onMultiSavePressed();
            },
          ),
        MenuFlyoutItem(
          leading: Icon(FluentIcons.save),
          onPressed: () => save(data, index),
          text: Text(I18n.of(context).save),
        ),
        if (ClipboardPlugin.supported)
          MenuFlyoutItem(
            text: Text(I18n.of(context).copy),
            leading: Icon(FluentIcons.copy),
            onPressed: () => ClipboardPlugin.copy(context, data, index),
          ),
        MenuFlyoutItem(
          text: Text(I18n.of(context).copymessage),
          leading: Icon(FluentIcons.library),
          onPressed: () async {
            final str = ref
                .read(userSettingProvider.notifier)
                .illustToShareInfoText(data);
            await Clipboard.setData(ClipboardData(text: str));
            BotToast.showText(text: I18n.of(context).copied_to_clipboard);
          },
        ),
        MenuFlyoutItem(
          text: Text(I18n.of(context).share),
          leading: Icon(FluentIcons.share),
          onPressed: () async {
            final link = "https://www.pixiv.net/artworks/${widget.id}";
            SharePlus.instance.share(ShareParams(text: link));
          },
        ),
        MenuFlyoutItem(
          leading: Icon(FluentIcons.link),
          text: Text(I18n.of(context).link),
          onPressed: () async {
            await Clipboard.setData(
              ClipboardData(
                text: "https://www.pixiv.net/artworks/${widget.id}",
              ),
            );
            BotToast.showText(text: I18n.of(context).copied_to_clipboard);
          },
        ),
        MenuFlyoutItem(
          text: Text(I18n.of(context).ban),
          leading: Icon(FluentIcons.brightness),
          onPressed: () async {
            await ref
                .read(muteStoreProvider.notifier)
                .insertBanIllusts(
                  BanIllustIdPersist(
                    illustId: widget.id.toString(),
                    name: data.title,
                  ),
                );
          },
        ),
        MenuFlyoutItem(
          text: Text(I18n.of(context).report),
          leading: Icon(FluentIcons.report_document),
          onPressed: () async {
            await showDialog(
              context: context,
              builder: (context) {
                return ContentDialog(
                  title: Text(I18n.of(context).report),
                  content: Text(I18n.of(context).report_message),
                  actions: <Widget>[
                    HyperlinkButton(
                      child: Text(I18n.of(context).cancel),
                      onPressed: () {
                        Navigator.of(context).pop("CANCEL");
                      },
                    ),
                    HyperlinkButton(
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
      ],
    );
  }
}

/// 相关图片
class MoreItem extends StatelessWidget {
  final int index;
  final List<Illusts> list;
  final Future Function(Illusts illust, int index) save;

  MoreItem(this.index, this.list, this.save);

  @override
  Widget build(BuildContext context) {
    return ContextMenu(
      child: IconButton(
        onPressed: () {
          Leader.push(
            context,
            PictureListPage(
              illustsList: list,
              illusts: list[index],
              lightingStoreTag: null,
            ),
            icon: const Icon(FluentIcons.picture),
            title: Text(I18n.of(context).illust_id + ': ${list[index].id}'),
          );
        },
        icon: PixivImage(
          list[index].imageUrls.squareMedium,
          enableMemoryCache: false,
        ),
      ),
      items: [
        MenuFlyoutItem(
          text: Text(I18n.of(context).save),
          onPressed: () => save(list[index], index),
        ),
      ],
    );
  }
}
