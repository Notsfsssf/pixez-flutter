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
import 'package:cached_network_image/cached_network_image.dart';
import 'package:dio/dio.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pixez/component/common_back_area.dart';
import 'package:pixez/component/null_hero.dart';
import 'package:pixez/component/painter_avatar.dart';
import 'package:pixez/component/pixiv_image.dart';
import 'package:pixez/file_service_plugin.dart';
import 'package:pixez/er/hoster.dart';
import 'package:pixez/er/pixiv_image_source.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/utils/haptic_util.dart';
import 'package:pixez/models/illust.dart';
import 'package:pixez/network/api_client.dart';
import 'package:pixez/page/follow/follow_list.dart';
import 'package:pixez/page/novel/user/novel_users_page.dart';
import 'package:pixez/page/painter/painter_list.dart';
import 'package:pixez/page/picture/user_follow_button.dart';
import 'package:pixez/page/report/report_items_page.dart';
import 'package:pixez/page/shield/shield_page.dart';
import 'package:pixez/page/user/bookmark/bookmark_page.dart';
import 'package:pixez/page/user/detail/user_detail.dart';
import 'package:pixez/page/user/user_store.dart';
import 'package:pixez/page/user/works/works_page.dart';
import 'package:pixez/store/mute_store.dart';
import 'package:pixez/store/save_store.dart';
import 'package:pixez/store/user_setting.dart';
import 'package:share_plus/share_plus.dart';

/*
🎵 Lyn-The Whims of Fate🎵
flutter目前3.x以上是支持处理多tab的nestedscrollview的，不需要extended lib，当然extended lib确实比较方便，但是6.0。0存在手势打断的问题
如果正在求证是否内置的NestedScrollView就能够满足User profile布局，答案是可以的
可以参见flutter create --sample=widgets.NestedScrollView.1 mysample，你需要把多个tab的列表状态提升到这个User Page上，然后用PageStoreKey记住位置
*/
class UsersPage extends ConsumerStatefulWidget {
  final int id;
  final String? heroTag;

  const UsersPage({Key? key, required this.id, this.heroTag}) : super(key: key);

  @override
  _UsersPageState createState() => _UsersPageState();
}

class _UsersPageState extends ConsumerState<UsersPage>
    with TickerProviderStateMixin {
  late UserState userState;
  late TabController _tabController;
  late ScrollController _scrollController;
  bool backToTopVisible = false;

  /// Stable per-page keys for the work / bookmark feed providers owned by the
  /// nested [WorksPage] and [BookMarkNestedPage] tabs.
  late final String _workStoreTag = '${identityHashCode(this)}_work';
  late final String _bookmarkStoreTag = '${identityHashCode(this)}_bookmark';

  String _userWorkType = 'illust';

  UserStoreProvider get _userStoreProvider =>
      userStoreProvider(widget.id, null);

  @override
  void initState() {
    _tabController = TabController(length: 3, vsync: this);
    _scrollController = ScrollController();
    _scrollController.addListener(() {
      if (_scrollController.hasClients) {
        if (_scrollController.offset > 100) {
          if (!backToTopVisible) {
            setState(() {
              backToTopVisible = true;
            });
          }
        } else {
          if (backToTopVisible) {
            setState(() {
              backToTopVisible = false;
            });
          }
        }
      }
    });
    super.initState();
    Future.microtask(() => ref.read(_userStoreProvider.notifier).firstFetch());
    ref.read(muteStoreProvider.notifier).fetchBanUserIds();
  }

  @override
  void dispose() {
    _scrollController.dispose();
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    userState = ref.watch(_userStoreProvider);
    final banUserIds = ref.watch(
      muteStoreProvider.select((state) => state.banUserIds),
    );
    if (banUserIds.isNotEmpty) {
      if (banUserIds
          .map((element) => int.parse(element.userId!))
          .contains(widget.id)) {
        return Scaffold(
          appBar: AppBar(backgroundColor: Colors.transparent, elevation: 0.0),
          extendBodyBehindAppBar: true,
          extendBody: true,
          body: Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                Text('X_X'),
                Text('${widget.id}'),
                MaterialButton(
                  color: Theme.of(context).colorScheme.secondary,
                  textColor: Colors.white,
                  child: Text(I18n.of(context).shielding_settings),
                  onPressed: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (BuildContext context) => ShieldPage(),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        );
      }
    }

    if (userState.errorMessage != null && userState.user == null) {
      if (userState.errorMessage!.contains("404")) {
        return Scaffold(
          appBar: AppBar(),
          body: Container(child: Center(child: Text('404 not found'))),
        );
      }
      return Scaffold(
        appBar: AppBar(),
        body: Container(
          child: Center(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.center,
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.max,
              children: <Widget>[
                Padding(
                  padding: const EdgeInsets.all(8.0),
                  child: Text(
                    'Http error\n${userState.errorMessage}',
                    maxLines: 5,
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(8.0),
                  child: MaterialButton(
                    color: Theme.of(context).colorScheme.primary,
                    onPressed: () {
                      ref.read(_userStoreProvider.notifier).firstFetch();
                    },
                    child: Text(I18n.of(context).refresh),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }
    if (userState.user == null) {
      return Scaffold(
        appBar: AppBar(),
        body: Container(
          child: Center(
            child: CircularProgressIndicator(
              color: Theme.of(context).colorScheme.primary,
            ),
          ),
        ),
      );
    }
    return _buildBody(context);
  }

  Widget _buildBody(BuildContext context) {
    return Container(
      child: Scaffold(
        body: NestedScrollView(
          controller: _scrollController,
          body: TabBarView(
            controller: _tabController,
            children: [
              WorksPage(
                id: widget.id,
                storeTag: _workStoreTag,
                portal: "Work",
                workType: _userWorkType,
                onWorkTypeChange: (String newType) {
                  setState(() {
                    _userWorkType = newType;
                  });
                },
              ),
              BookMarkNestedPage(
                id: widget.id,
                storeTag: _bookmarkStoreTag,
                portal: "Book",
              ),
              UserDetailPage(
                key: PageStorageKey('Tab2'),
                userDetail: userState.userDetail,
                isNewNested: true,
              ),
            ],
          ),
          headerSliverBuilder:
              (BuildContext context, bool? innerBoxIsScrolled) {
                return _HeaderSlivers(innerBoxIsScrolled, context);
              },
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
          expandedHeight:
              userState.userDetail?.profile.background_image_url != null
              ? MediaQuery.of(context).size.width / 2 +
                    205 -
                    MediaQuery.of(context).padding.top
              : 300,
          leading: CommonBackArea(),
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

  //为什么会需要这段？因为外部Column无法使子元素贴紧，子元素之间在真机上总是有spacing，所以底部又需要一个cardColor来填充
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

  Widget _buildBackground(BuildContext context) {
    return Container(
      width: MediaQuery.of(context).size.width,
      height: userState.userDetail?.profile.background_image_url != null
          ? MediaQuery.of(context).size.width / 2
          : MediaQuery.of(context).padding.top + 160,
      child: userState.userDetail != null
          ? userState.userDetail!.profile.background_image_url != null
                ? InkWell(
                    onLongPress: () {
                      showDialog(
                        context: context,
                        builder: (context) {
                          return AlertDialog(
                            title: Text(I18n.of(context).save),
                            content: ClipRRect(
                              borderRadius: BorderRadius.circular(12),
                              child: CachedNetworkImage(
                                imageUrl: userState
                                    .userDetail!
                                    .profile
                                    .background_image_url!,
                                fit: BoxFit.cover,
                                cacheManager: pixivCacheManager,
                                httpHeaders: Hoster.header(
                                  url: userState
                                      .userDetail!
                                      .profile
                                      .background_image_url,
                                ),
                              ),
                            ),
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
                                    userState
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
                          userState.userDetail!.profile.background_image_url!,
                      fit: BoxFit.fitWidth,
                      cacheManager: pixivCacheManager,
                      httpHeaders: Hoster.header(
                        url: userState.userDetail!.profile.background_image_url,
                      ),
                    ),
                  )
                : Container(color: Theme.of(context).colorScheme.secondary)
          : Container(),
    );
  }

  PopupMenuButton<int> _buildPopMenu(BuildContext context) {
    return PopupMenuButton<int>(
      onSelected: (index) async {
        switch (index) {
          case 0:
            ref.read(_userStoreProvider.notifier).follow(needPrivate: true);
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
                      userState.userDetail!.user.name,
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
                      'painter:${userState.userDetail?.user.name ?? ''}\npid:${widget.id}',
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
                      userState.userDetail!.user.name,
                    ),
              );
              break;
            }
          case 4:
            Navigator.of(context).push(
              MaterialPageRoute(
                builder: (BuildContext context) {
                  return NovelUsersPage(id: widget.id);
                },
              ),
            );
          case 5:
            Navigator.of(context).push(
              MaterialPageRoute(
                builder: (BuildContext context) {
                  return Scaffold(
                    appBar: AppBar(title: Text(I18n.of(context).related_users)),
                    body: PainterList(
                      futureGet: () => apiClient.getUserRelated(widget.id),
                    ),
                  );
                },
              ),
            );
          default:
        }
      },
      itemBuilder: (context) {
        return [
          if (!userState.isFollow)
            PopupMenuItem<int>(
              value: 0,
              child: Text(I18n.of(context).quietly_follow),
            ),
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
            child: Text(I18n.of(context).novel_page),
          ),
          PopupMenuItem<int>(
            value: 5,
            child: Text(I18n.of(context).related_users),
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
              userState.user?.name ?? "",
              style: Theme.of(context).textTheme.titleLarge,
            ),
            Text(
              userState.userDetail == null
                  ? ""
                  : '${userState.userDetail!.profile.total_follow_users} ${I18n.of(context).follow}',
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
              tag: userState.user?.name ?? "" + widget.heroTag.toString(),
              child: Text(
                userState.user?.name ?? "",
                style: Theme.of(context).textTheme.titleLarge,
              ),
            ),
            InkWell(
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (BuildContext context) {
                      return Scaffold(
                        appBar: AppBar(title: Text(I18n.of(context).followed)),
                        body: FollowList(id: widget.id),
                      );
                    },
                  ),
                );
              },
              child: Text(
                userState.userDetail == null
                    ? ""
                    : '${userState.userDetail!.profile.total_follow_users} ${I18n.of(context).follow}',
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
        child: SelectionArea(
          child: SingleChildScrollView(
            child: Text(
              userState.userDetail == null
                  ? ""
                  : '${userState.userDetail!.user.comment}',
              style: Theme.of(context).textTheme.bodySmall,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    Widget w = _buildAvatarFollow(context);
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
        Align(child: w, alignment: Alignment.bottomCenter),
      ],
    );
  }

  Container _buildAvatarFollow(BuildContext context) {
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
            child: NullHero(
              tag:
                  userState.user!.profileImageUrls.medium +
                  widget.heroTag.toString(),
              child: PainterAvatar(
                url: userState.user!.profileImageUrls.medium,
                size: Size(80, 80),
                onTap: () {
                  showDialog(
                    context: context,
                    builder: (context) {
                      return AlertDialog(
                        title: Text(I18n.of(context).save_painter_avatar),
                        content: ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: CachedNetworkImage(
                            imageUrl: userState.user!.profileImageUrls.medium,
                            fit: BoxFit.cover,
                            cacheManager: pixivCacheManager,
                            httpHeaders: Hoster.header(
                              url: userState.user!.profileImageUrls.medium,
                            ),
                          ),
                        ),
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
                },
                id: userState.user!.id,
              ),
            ),
          ),
          Container(
            child: userState.userDetail == null
                ? Container(
                    padding: const EdgeInsets.only(right: 16.0, bottom: 4.0),
                    child: CircularProgressIndicator(
                      color: Theme.of(context).colorScheme.secondary,
                    ),
                  )
                : Padding(
                    padding: const EdgeInsets.only(right: 16.0, bottom: 4.0),
                    child: UserFollowButton(
                      id: widget.id,
                      followed: userState.isFollow,
                      onPressed: () async {
                        await ref
                            .read(_userStoreProvider.notifier)
                            .follow(needPrivate: false);
                      },
                      onConfirm: (follow, restrict) {
                        ref
                            .read(_userStoreProvider.notifier)
                            .followWithRestrict(follow, restrict);
                      },
                    ),
                  ),
          ),
        ],
      ),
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
    var url = userState.userDetail!.user.profileImageUrls.medium;
    String meme = url.split(".").last;
    if (meme.isEmpty) meme = "jpg";
    var replaceAll = userState.userDetail!.user.name
        .replaceAll("/", "")
        .replaceAll("\\", "")
        .replaceAll(":", "")
        .replaceAll("*", "")
        .replaceAll("?", "")
        .replaceAll(">", "")
        .replaceAll("|", "")
        .replaceAll("<", "");
    String fileName = "${replaceAll}_${userState.userDetail!.user.id}.${meme}";
    try {
      String tempFile = (await getTemporaryDirectory()).path + "/$fileName";
      final dio = Dio(BaseOptions(headers: Hoster.header(url: url)));
      final userSetting = ref.read(userSettingProvider);
      if (userSetting.networkMode.usesAppTransport) {
        dio.httpClientAdapter = await ApiClient.createCompatibleClient();
      }
      final sourceUrl = PixivImageSource.resolve(
        url,
        networkMode: userSetting.networkMode,
        pictureSource: userSetting.pictureSource,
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
                  id: userState.userDetail!.user.id,
                  name: replaceAll,
                  profileImageUrls: userState.userDetail!.user.profileImageUrls,
                  isFollowed: userState.userDetail!.user.isFollowed,
                  account: userState.userDetail!.user.account,
                  comment: userState.userDetail!.user.comment,
                ),
                metaPages: [],
                type: '',
                width: 0,
                series: null,
                totalComments: 0,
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
}

class StickyTabBarDelegate extends SliverPersistentHeaderDelegate {
  final TabBar child;

  StickyTabBarDelegate({required this.child});

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    return Container(child: this.child, color: Theme.of(context).cardColor);
  }

  @override
  double get maxExtent => this.child.preferredSize.height;

  @override
  double get minExtent => this.child.preferredSize.height;

  @override
  bool shouldRebuild(SliverPersistentHeaderDelegate oldDelegate) {
    return false;
  }
}

class ColoredTabBar extends Container implements PreferredSizeWidget {
  ColoredTabBar(this.color, this.tabBar);

  final Color color;
  final TabBar tabBar;

  @override
  Size get preferredSize => tabBar.preferredSize;

  @override
  Widget build(BuildContext context) => Container(color: color, child: tabBar);
}
