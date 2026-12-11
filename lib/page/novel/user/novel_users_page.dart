import 'dart:io';

import 'package:bot_toast/bot_toast.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:dio/dio.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pixez/component/null_hero.dart';
import 'package:pixez/component/painter_avatar.dart';
import 'package:pixez/component/pixiv_image.dart';
import 'package:pixez/file_service_plugin.dart';
import 'package:pixez/er/hoster.dart';
import 'package:pixez/er/pixiv_image_source.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/models/illust.dart';
import 'package:pixez/network/api_client.dart';
import 'package:pixez/page/follow/follow_list.dart';
import 'package:pixez/page/novel/user/novel_user_bookmark_page.dart';
import 'package:pixez/page/novel/user/novel_user_work_page.dart';
import 'package:pixez/page/report/report_items_page.dart';
import 'package:pixez/page/user/detail/user_detail.dart';
import 'package:pixez/page/user/user_store.dart';
import 'package:pixez/page/user/users_page.dart';
import 'package:pixez/store/account_store.dart';
import 'package:pixez/store/mute_store.dart';
import 'package:pixez/store/save_store.dart';
import 'package:pixez/store/user_setting.dart';
import 'package:pixez/utils/haptic_util.dart';
import 'package:share_plus/share_plus.dart';

class NovelUsersPage extends ConsumerStatefulWidget {
  final int id;
  final String? heroTag;

  const NovelUsersPage({Key? key, required this.id, this.heroTag})
    : super(key: key);

  @override
  ConsumerState<NovelUsersPage> createState() => _NovelUsersPageState();
}

class _NovelUsersPageState extends ConsumerState<NovelUsersPage>
    with TickerProviderStateMixin {
  late TabController _tabController;
  late final String _workTag = '${identityHashCode(this)}work';
  late final String _bookMarkTag = '${identityHashCode(this)}bookmark';
  late ScrollController _scrollController;
  UserState _userState = const UserState();

  @override
  void initState() {
    _tabController = TabController(length: 3, vsync: this);
    _scrollController = ScrollController();
    super.initState();
    Future.microtask(() {
      ref.read(userStoreProvider(widget.id, null).notifier).firstFetch();
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    _userState = ref.watch(userStoreProvider(widget.id, null));
    return Scaffold(
      body: NestedScrollView(
        headerSliverBuilder: (BuildContext context, bool? innerBoxIsScrolled) {
          return _HeaderSlivers(innerBoxIsScrolled, context);
        },
        body: TabBarView(
          controller: _tabController,
          children: [
            NovelUserWorkPage(id: widget.id, tag: _workTag),
            NovelUserBookmarkPage(id: widget.id, tag: _bookMarkTag),
            UserDetailPage(
              key: PageStorageKey('NovelTab2'),
              userDetail: _userState.userDetail,
              isNewNested: true,
              isNovel: true,
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _HeaderSlivers(bool? innerBoxIsScrolled, BuildContext context) {
    return [
      SliverOverlapAbsorber(
        handle: NestedScrollView.sliverOverlapAbsorberHandleFor(context),
        sliver: SliverAppBar(
          pinned: true,
          elevation: 0.0,
          forceElevated: innerBoxIsScrolled ?? false,
          expandedHeight: 280,
          actions: <Widget>[
            Builder(
              builder: (context) {
                return IconButton(
                  icon: Icon(Icons.share),
                  onPressed: () {
                    final box = context.findRenderObject() as RenderBox?;
                    final pos = box != null
                        ? box.localToGlobal(Offset.zero) & box.size
                        : null;
                    final link = "https://www.pixiv.net/users/${widget.id}";
                    SharePlus.instance.share(
                      ShareParams(text: link, sharePositionOrigin: pos),
                    );
                  },
                );
              },
            ),
            _buildPopMenu(context),
          ],
          flexibleSpace: FlexibleSpaceBar(
            collapseMode: CollapseMode.pin,
            background: Container(
              color: Theme.of(context).cardColor,
              child: Stack(
                children: <Widget>[
                  _buildBackground(context),
                  _buildFakeBg(context),
                  Align(
                    alignment: Alignment.bottomCenter,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        _buildHeader(context),
                        Container(
                          color: Theme.of(context).cardColor,
                          child: Column(
                            children: <Widget>[
                              _buildNameFollow(context),
                              _buildComment(context),
                              Tab(text: " "),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          bottom: ColoredTabBar(
            Theme.of(context).cardColor,
            TabBar(
              controller: _tabController,
              onTap: (index) {
                HapticUtil.selectionClick();
                if (_tabController.index == index &&
                    _scrollController.hasClients) {
                  _scrollController.animateTo(
                    0,
                    duration: const Duration(milliseconds: 300),
                    curve: Curves.easeOut,
                  );
                }
              },
              indicatorSize: TabBarIndicatorSize.label,
              tabs: [
                Tab(text: I18n.of(context).works),
                Tab(text: I18n.of(context).bookmark),
                Tab(text: I18n.of(context).user_page_info_title),
              ],
            ),
          ),
        ),
      ),
    ];
  }

  Widget _buildBackground(BuildContext context) {
    return Container(
      width: MediaQuery.of(context).size.width,
      height: MediaQuery.of(context).padding.top + 160,
      child: _userState.userDetail != null
          ? _userState.userDetail!.profile.background_image_url != null
                ? InkWell(
                    onLongPress: () {
                      showDialog(
                        context: context,
                        builder: (context) {
                          return AlertDialog(
                            title: Text(I18n.of(context).save),
                            actions: [
                              TextButton(
                                onPressed: () async {
                                  Navigator.of(context).pop();
                                },
                                child: Text(I18n.of(context).cancel),
                              ),
                              TextButton(
                                onPressed: () async {
                                  Navigator.of(context).pop();
                                  await _saveUserBg(
                                    _userState
                                        .userDetail!
                                        .profile
                                        .background_image_url!,
                                  );
                                },
                                child: Text(I18n.of(context).ok),
                              ),
                            ],
                          );
                        },
                      );
                    },
                    child: CachedNetworkImage(
                      imageUrl:
                          _userState.userDetail!.profile.background_image_url!,
                      fit: BoxFit.fitWidth,
                      cacheManager: pixivCacheManager,
                      httpHeaders: Hoster.header(
                        url:
                            _userState.userDetail!.profile.background_image_url,
                      ),
                    ),
                  )
                : Container(color: Theme.of(context).colorScheme.secondary)
          : Container(),
    );
  }

  _saveUserBg(String url) async {
    try {
      final userSetting = ref.read(userSettingProvider);
      final sourceUrl = PixivImageSource.resolve(
        url,
        networkMode: userSetting.networkMode,
        pictureSource: userSetting.pictureSource,
      );
      final result = await pixivCacheManager!.downloadFile(
        sourceUrl,
        authHeaders: {'referer': 'https://app-api.pixiv.net/'},
      );
      final bytes = await result.file.readAsBytes();
      await FileServicePlugin.saveBytes(bytes, "${widget.id}_bg.jpg");
      BotToast.showText(text: I18n.of(context).saved);
    } catch (e) {
      print(e);
    }
  }

  Future _saveUserC() async {
    var url = _userState.userDetail!.user.profileImageUrls.medium;
    String meme = url.split(".").last;
    if (meme.isEmpty) meme = "jpg";
    var replaceAll = _userState.userDetail!.user.name
        .replaceAll("/", "")
        .replaceAll("\\", "")
        .replaceAll(":", "")
        .replaceAll("*", "")
        .replaceAll("?", "")
        .replaceAll(">", "")
        .replaceAll("|", "")
        .replaceAll("<", "");
    String fileName = "${replaceAll}_${_userState.userDetail!.user.id}.${meme}";
    try {
      String tempFile = (await getTemporaryDirectory()).path + "/$fileName";
      final dio = Dio(BaseOptions(headers: Hoster.header(url: url)));
      if (ref.read(userSettingProvider).networkMode.usesAppTransport) {
        dio.httpClientAdapter = await ApiClient.createCompatibleClient();
      }
      final sourceUrl = PixivImageSource.resolve(
        url,
        networkMode: ref.read(userSettingProvider).networkMode,
        pictureSource: ref.read(userSettingProvider).pictureSource,
      );
      await dio.download(sourceUrl, tempFile, deleteOnError: true);
      File file = File(tempFile);
      if (file.existsSync()) {
        await ref
            .read(saveStoreProvider)
            .saveToGallery(
              file.readAsBytesSync(),
              Illusts(
                user: User(
                  id: _userState.userDetail!.user.id,
                  name: replaceAll,
                  profileImageUrls:
                      _userState.userDetail!.user.profileImageUrls,
                  isFollowed: _userState.userDetail!.user.isFollowed,
                  account: _userState.userDetail!.user.account,
                  comment: _userState.userDetail!.user.comment,
                ),
                metaPages: [],
                type: '',
                width: 0,
                totalComments: 0,
                series: null,
                totalBookmarks: 0,
                visible: false,
                isMuted: false,
                sanityLevel: 0,
                tags: [],
                caption: '',
                pageCount: 0,
                metaSinglePage: MetaSinglePage(originalImageUrl: ''),
                tools: [],
                height: 0,
                restrict: 0,
                createDate: '',
                id: 0,
                xRestrict: 0,
                imageUrls: ImageUrls(squareMedium: '', medium: '', large: ''),
                title: '',
                isBookmarked: false,
                totalView: 0,
                illustAIType: 1,
              ),
              fileName,
            );
        BotToast.showText(text: I18n.of(context).complete);
      } else
        BotToast.showText(text: I18n.of(context).failed);
    } catch (e) {
      print(e);
    }
  }

  PopupMenuButton<int> _buildPopMenu(BuildContext context) {
    return PopupMenuButton<int>(
      onSelected: (index) async {
        switch (index) {
          case 0:
            ref
                .read(userStoreProvider(widget.id, null).notifier)
                .follow(needPrivate: true);
            break;
          case 1:
            {
              final result = await showDialog(
                context: context,
                builder: (context) {
                  return AlertDialog(
                    title: Text('${I18n.of(context).block_user}?'),
                    actions: <Widget>[
                      TextButton(
                        child: Text("OK"),
                        onPressed: () {
                          Navigator.of(context).pop("OK");
                        },
                      ),
                      TextButton(
                        child: Text("CANCEL"),
                        onPressed: () {
                          Navigator.of(context).pop();
                        },
                      ),
                    ],
                  );
                },
              );
              if (result == "OK") {
                await ref
                    .read(muteStoreProvider.notifier)
                    .insertBanUserId(
                      widget.id.toString(),
                      _userState.userDetail!.user.name,
                    );
                Navigator.of(context).pop();
              }
            }
            break;
          case 2:
            {
              Clipboard.setData(
                ClipboardData(
                  text:
                      'painter:${_userState.userDetail?.user.name ?? ''}\npid:${widget.id}',
                ),
              );
              BotToast.showText(text: I18n.of(context).copied_to_clipboard);
              break;
            }
          case 3:
            {
              Reporter.show(
                context,
                () async => await ref
                    .read(muteStoreProvider.notifier)
                    .insertBanUserId(
                      widget.id.toString(),
                      _userState.userDetail!.user.name,
                    ),
              );
              break;
            }
          case 4:
            Navigator.of(context).push(
              MaterialPageRoute(
                builder: (BuildContext context) {
                  return UsersPage(id: widget.id);
                },
              ),
            );
          default:
        }
      },
      itemBuilder: (context) {
        return [
          PopupMenuItem<int>(
            value: 1,
            child: Text(I18n.of(context).block_user),
          ),
          PopupMenuItem<int>(
            value: 2,
            child: Text(I18n.of(context).copymessage),
          ),
          PopupMenuItem<int>(value: 3, child: Text(I18n.of(context).report)),
          PopupMenuItem<int>(
            value: 4,
            child: Text(I18n.of(context).illust_page),
          ),
        ];
      },
    );
  }

  Widget _buildFakeNameFollow(BuildContext context) {
    return Container(
      width: MediaQuery.of(context).size.width,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              _userState.user?.name ?? "",
              style: Theme.of(context).textTheme.titleLarge,
            ),
            Text(
              _userState.userDetail == null
                  ? ""
                  : '${_userState.userDetail!.profile.total_follow_users} ${I18n.of(context).follow}',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildNameFollow(BuildContext context) {
    return Container(
      color: Theme.of(context).cardColor,
      width: MediaQuery.of(context).size.width,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            NullHero(
              tag: _userState.user?.name ?? "" + widget.heroTag.toString(),
              child: SelectionArea(
                child: Text(
                  _userState.user?.name ?? "",
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
            ),
            InkWell(
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (BuildContext context) {
                      return Scaffold(
                        appBar: AppBar(title: Text(I18n.of(context).followed)),
                        body: FollowList(id: widget.id, isNovel: true),
                      );
                    },
                  ),
                );
              },
              child: Text(
                _userState.userDetail == null
                    ? ""
                    : '${_userState.userDetail!.profile.total_follow_users} ${I18n.of(context).follow}',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildComment(BuildContext context) {
    return Container(
      color: Theme.of(context).cardColor,
      width: MediaQuery.of(context).size.width,
      height: 60,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4.0, horizontal: 16.0),
        child: SelectionContainer.disabled(
          child: SingleChildScrollView(
            child: Text(
              _userState.userDetail == null
                  ? ""
                  : '${_userState.userDetail!.user.comment}',
              style: Theme.of(context).textTheme.bodySmall,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    return Stack(
      children: <Widget>[
        Container(
          padding: EdgeInsets.only(top: 25),
          alignment: Alignment.bottomCenter,
          child: SizedBox(
            height: 55.0,
            child: Container(color: Theme.of(context).cardColor),
          ),
        ),
        Align(
          child: _buildAvatarFollow(context),
          alignment: Alignment.bottomCenter,
        ),
      ],
    );
  }

  _showSaveAvatarDialog() {
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: Text(I18n.of(context).save_painter_avatar),
          actions: [
            TextButton(
              onPressed: () async {
                Navigator.of(context).pop();
              },
              child: Text(I18n.of(context).cancel),
            ),
            TextButton(
              onPressed: () async {
                Navigator.of(context).pop();
                await _saveUserC();
              },
              child: Text(I18n.of(context).ok),
            ),
          ],
        );
      },
    );
  }

  Widget _buildAvatarFollow(BuildContext context) {
    final account = ref.watch(accountStoreProvider).now;
    return Container(
      child: Row(
        mainAxisSize: MainAxisSize.max,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: 16.0,
              vertical: 0.0,
            ),
            child: _userState.user != null
                ? NullHero(
                    tag:
                        _userState.user!.profileImageUrls.medium +
                        widget.heroTag.toString(),
                    child: PainterAvatar(
                      url: _userState.user!.profileImageUrls.medium,
                      size: Size(80, 80),
                      onTap: () {
                        _showSaveAvatarDialog();
                      },
                      id: _userState.user!.id,
                    ),
                  )
                : Container(width: 80, height: 80),
          ),
          Container(
            child: _userState.userDetail == null
                ? Container(
                    padding: const EdgeInsets.only(right: 16.0, bottom: 4.0),
                    child: CircularProgressIndicator(
                      color: Theme.of(context).colorScheme.secondary,
                    ),
                  )
                : Padding(
                    padding: const EdgeInsets.only(right: 16.0, bottom: 4.0),
                    child: _userState.isFollow
                        ? MaterialButton(
                            textColor: Colors.white,
                            padding: EdgeInsets.symmetric(
                              horizontal: 20.0,
                              vertical: 0,
                            ),
                            color: Theme.of(context).colorScheme.secondary,
                            onPressed: () {
                              if (account != null) {
                                if (int.parse(account.userId) != widget.id) {
                                  ref
                                      .read(
                                        userStoreProvider(
                                          widget.id,
                                          null,
                                        ).notifier,
                                      )
                                      .follow(needPrivate: false);
                                } else {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(
                                        'Who is the most beautiful person in the world?',
                                      ),
                                    ),
                                  );
                                }
                              }
                            },
                            child: Text(I18n.of(context).followed),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.all(
                                Radius.circular(20),
                              ),
                            ),
                          )
                        : OutlinedButton(
                            style: OutlinedButton.styleFrom(
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(18.0),
                              ),
                              side: BorderSide(),
                              padding: EdgeInsets.symmetric(
                                horizontal: 20.0,
                                vertical: 0,
                              ),
                            ),
                            onPressed: () {
                              if (account != null) {
                                if (int.parse(account.userId) != widget.id) {
                                  ref
                                      .read(
                                        userStoreProvider(
                                          widget.id,
                                          null,
                                        ).notifier,
                                      )
                                      .follow(needPrivate: false);
                                } else {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(
                                        'Who is the most beautiful person in the world?',
                                      ),
                                    ),
                                  );
                                }
                              }
                            },
                            child: Text(
                              I18n.of(context).follow,
                              style: TextStyle(
                                color: Theme.of(context)
                                    .textTheme
                                    .bodyLarge!
                                    .color,
                              ),
                            ),
                          ),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildFakeBg(BuildContext context) {
    return Align(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Container(height: 55, color: Theme.of(context).cardColor),
          Container(
            color: Theme.of(context).cardColor,
            child: Column(
              children: <Widget>[
                _buildFakeNameFollow(context),
                Container(height: 60),
                Tab(text: " "),
              ],
            ),
          ),
        ],
      ),
      alignment: Alignment.bottomCenter,
    );
  }
}
