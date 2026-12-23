import 'dart:io';

import 'package:bot_toast/bot_toast.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:dio/dio.dart';
import 'package:fluent_ui/fluent_ui.dart';
import 'package:pixez/er/leader.dart';
import 'package:flutter/services.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pixez/document_plugin.dart';
import 'package:pixez/er/hoster.dart';
import 'package:pixez/er/pixiv_image_source.dart';
import 'package:pixez/fluent/component/context_menu.dart';
import 'package:pixez/fluent/component/painter_avatar.dart';
import 'package:pixez/fluent/component/pixiv_image.dart';
import 'package:pixez/fluent/page/follow/follow_list.dart';
import 'package:pixez/fluent/page/novel/user/novel_user_bookmark_page.dart';
import 'package:pixez/fluent/page/novel/user/novel_user_work_page.dart';
import 'package:pixez/fluent/page/report/report_items_page.dart';
import 'package:pixez/fluent/page/user/detail/user_detail.dart';
import 'package:pixez/fluent/page/user/users_page.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/models/illust.dart';
import 'package:pixez/network/api_client.dart';
import 'package:pixez/page/user/user_store.dart';
import 'package:pixez/store/account_store.dart';
import 'package:pixez/store/mute_store.dart';
import 'package:pixez/store/save_store.dart';
import 'package:pixez/store/user_setting.dart';
import 'package:share_plus/share_plus.dart';

class NovelUsersPage extends ConsumerStatefulWidget {
  final int id;
  final String? heroTag;

  const NovelUsersPage({Key? key, required this.id, this.heroTag})
    : super(key: key);

  @override
  ConsumerState<NovelUsersPage> createState() => _NovelUsersPageState();
}

class _NovelUsersPageState extends ConsumerState<NovelUsersPage> {
  late final String _workTag = '${identityHashCode(this)}work';
  late final String _bookMarkTag = '${identityHashCode(this)}bookmark';
  int _tabIndex = 0;
  UserState _userState = const UserState();

  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      ref.read(userStoreProvider(widget.id, null).notifier).firstFetch();
    });
  }

  @override
  Widget build(BuildContext context) {
    _userState = ref.watch(userStoreProvider(widget.id, null));
    final theme = FluentTheme.of(context);

    return ScaffoldPage(
      padding: EdgeInsets.zero,
      content: Column(
        children: [
          _buildTopHeader(context, theme),
          Expanded(
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16.0,
                    vertical: 8.0,
                  ),
                  child: Row(
                    children: [
                      _tabIndex == 0
                          ? FilledButton(
                              onPressed: () => setState(() => _tabIndex = 0),
                              child: Text(I18n.of(context).works),
                            )
                          : Button(
                              onPressed: () => setState(() => _tabIndex = 0),
                              child: Text(I18n.of(context).works),
                            ),
                      const SizedBox(width: 8),
                      _tabIndex == 1
                          ? FilledButton(
                              onPressed: () => setState(() => _tabIndex = 1),
                              child: Text(I18n.of(context).bookmark),
                            )
                          : Button(
                              onPressed: () => setState(() => _tabIndex = 1),
                              child: Text(I18n.of(context).bookmark),
                            ),
                      const SizedBox(width: 8),
                      _tabIndex == 2
                          ? FilledButton(
                              onPressed: () => setState(() => _tabIndex = 2),
                              child: Text(I18n.of(context).user_page_info_title),
                            )
                          : Button(
                              onPressed: () => setState(() => _tabIndex = 2),
                              child: Text(I18n.of(context).user_page_info_title),
                            ),
                    ],
                  ),
                ),
                Expanded(
                  child: IndexedStack(
                    index: _tabIndex,
                    children: [
                      NovelUserWorkPage(id: widget.id, tag: _workTag),
                      NovelUserBookmarkPage(id: widget.id, tag: _bookMarkTag),
                      if (_userState.userDetail != null)
                        UserDetailPage(
                          key: const PageStorageKey('NovelTab2'),
                          userDetail: _userState.userDetail!,
                        )
                      else
                        const Center(child: ProgressRing()),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTopHeader(BuildContext context, FluentThemeData theme) {
    final bgUrl = _userState.userDetail?.profile.background_image_url;
    final account = ref.watch(accountStoreProvider).now;

    return Container(
      color: theme.cardColor,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Stack(
            children: [
              SizedBox(
                width: double.infinity,
                height: 140,
                child: bgUrl != null
                    ? ContextMenu(
                        items: [
                          MenuFlyoutItem(
                            leading: const Icon(FluentIcons.save),
                            text: Text(I18n.of(context).save),
                            onPressed: () => _showSaveBgDialog(bgUrl),
                          ),
                        ],
                        child: CachedNetworkImage(
                          imageUrl: bgUrl,
                          fit: BoxFit.cover,
                          cacheManager: pixivCacheManager,
                          httpHeaders: Hoster.header(url: bgUrl),
                        ),
                      )
                    : Container(color: theme.accentColor.withValues(alpha: 0.2)),
              ),
              Positioned(
                top: 8,
                right: 8,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Builder(
                      builder: (context) {
                        return IconButton(
                          icon: const Icon(FluentIcons.share),
                          onPressed: () {
                            final box =
                                context.findRenderObject() as RenderBox?;
                            final pos = box != null
                                ? box.localToGlobal(Offset.zero) & box.size
                                : null;
                            final link =
                                "https://www.pixiv.net/users/${widget.id}";
                            SharePlus.instance.share(
                              ShareParams(text: link, sharePositionOrigin: pos),
                            );
                          },
                        );
                      },
                    ),
                    _buildMoreMenu(context),
                  ],
                ),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                if (_userState.user != null)
                  PainterAvatar(
                    url: _userState.user!.profileImageUrls.medium,
                    size: const Size(64, 64),
                    onTap: _showSaveAvatarDialog,
                    id: _userState.user!.id,
                  )
                else
                  const SizedBox(width: 64, height: 64),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SelectableText(
                        _userState.user?.name ?? "",
                        style: theme.typography.subtitle,
                      ),
                      const SizedBox(height: 2),
                      HyperlinkButton(
                        onPressed: () {
                          Leader.push(
                            context,
                            ScaffoldPage(
                              header: PageHeader(
                                title: Text(I18n.of(context).followed),
                              ),
                              content: FollowList(
                                id: widget.id,
                                isNovel: true,
                              ),
                            ),
                            icon: const Icon(FluentIcons.follow_user),
                            title: Text(I18n.of(context).followed),
                          );
                        },
                        child: Text(
                          _userState.userDetail == null
                              ? ""
                              : '${_userState.userDetail!.profile.total_follow_users} ${I18n.of(context).follow}',
                          style: theme.typography.caption,
                        ),
                      ),
                    ],
                  ),
                ),
                if (_userState.userDetail == null)
                  const SizedBox(
                    width: 24,
                    height: 24,
                    child: ProgressRing(strokeWidth: 2),
                  )
                else if (_userState.isFollow)
                  FilledButton(
                    onPressed: () => _onFollowPressed(account),
                    child: Text(I18n.of(context).followed),
                  )
                else
                  Button(
                    onPressed: () => _onFollowPressed(account),
                    child: Text(I18n.of(context).follow),
                  ),
              ],
            ),
          ),
          if (_userState.userDetail != null &&
              (_userState.userDetail!.user.comment?.isNotEmpty ?? false))
            Padding(
              padding: const EdgeInsets.only(
                left: 16.0,
                right: 16.0,
                bottom: 8.0,
              ),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 56),
                child: SingleChildScrollView(
                  child: Text(
                    _userState.userDetail!.user.comment ?? '',
                    style: theme.typography.caption,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  void _onFollowPressed(dynamic account) {
    if (account == null) return;
    if (int.parse(account.userId) != widget.id) {
      ref
          .read(userStoreProvider(widget.id, null).notifier)
          .follow(needPrivate: false);
    } else {
      displayInfoBar(
        context,
        builder: (context, close) => InfoBar(
          title: const Text('Who is the most beautiful person in the world?'),
          severity: InfoBarSeverity.info,
          onClose: close,
        ),
      );
    }
  }

  Widget _buildMoreMenu(BuildContext context) {
    return DropDownButton(
      leading: const Icon(FluentIcons.more),
      items: [
        MenuFlyoutItem(
          text: Text(I18n.of(context).block_user),
          onPressed: () async {
            final result = await showDialog<String>(
              context: context,
              builder: (context) {
                return ContentDialog(
                  title: Text('${I18n.of(context).block_user}?'),
                  actions: [
                    Button(
                      child: Text(I18n.of(context).cancel),
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                    FilledButton(
                      child: Text(I18n.of(context).ok),
                      onPressed: () => Navigator.of(context).pop("OK"),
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
              if (mounted) Navigator.of(context).pop();
            }
          },
        ),
        MenuFlyoutItem(
          text: Text(I18n.of(context).copymessage),
          onPressed: () {
            Clipboard.setData(
              ClipboardData(
                text:
                    'painter:${_userState.userDetail?.user.name ?? ''}\npid:${widget.id}',
              ),
            );
            BotToast.showText(text: I18n.of(context).copied_to_clipboard);
          },
        ),
        MenuFlyoutItem(
          text: Text(I18n.of(context).report),
          onPressed: () {
            Reporter.show(
              context,
              () async => await ref
                  .read(muteStoreProvider.notifier)
                  .insertBanUserId(
                    widget.id.toString(),
                    _userState.userDetail!.user.name,
                  ),
            );
          },
        ),
        MenuFlyoutItem(
          text: Text(I18n.of(context).illust_page),
          onPressed: () {
            Leader.push(
              context,
              UsersPage(id: widget.id),
              icon: const Icon(FluentIcons.contact),
              title: Text(I18n.of(context).illust_page),
            );
          },
        ),
      ],
    );
  }

  void _showSaveBgDialog(String url) {
    showDialog(
      context: context,
      builder: (context) {
        return ContentDialog(
          title: Text(I18n.of(context).save),
          actions: [
            Button(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(I18n.of(context).cancel),
            ),
            FilledButton(
              onPressed: () async {
                Navigator.of(context).pop();
                await _saveUserBg(url);
              },
              child: Text(I18n.of(context).ok),
            ),
          ],
        );
      },
    );
  }

  void _showSaveAvatarDialog() {
    showDialog(
      context: context,
      builder: (context) {
        return ContentDialog(
          title: Text(I18n.of(context).save_painter_avatar),
          actions: [
            Button(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(I18n.of(context).cancel),
            ),
            FilledButton(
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

  Future<void> _saveUserBg(String url) async {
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
      await DocumentPlugin.save(bytes, "${widget.id}_bg.jpg");
      if (mounted) BotToast.showText(text: I18n.of(context).saved);
    } catch (e) {
      debugPrint(e.toString());
    }
  }

  Future<void> _saveUserC() async {
    final url = _userState.userDetail!.user.profileImageUrls.medium;
    String meme = url.split(".").last;
    if (meme.isEmpty) meme = "jpg";
    final replaceAll = _userState.userDetail!.user.name
        .replaceAll("/", "")
        .replaceAll("\\", "")
        .replaceAll(":", "")
        .replaceAll("*", "")
        .replaceAll("?", "")
        .replaceAll(">", "")
        .replaceAll("|", "")
        .replaceAll("<", "");
    final fileName = "${replaceAll}_${_userState.userDetail!.user.id}.$meme";
    try {
      final tempFile = "${(await getTemporaryDirectory()).path}/$fileName";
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
      final file = File(tempFile);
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
        if (mounted) BotToast.showText(text: I18n.of(context).complete);
      } else {
        if (mounted) BotToast.showText(text: I18n.of(context).failed);
      }
    } catch (e) {
      debugPrint(e.toString());
    }
  }
}
