import 'package:fluent_ui/fluent_ui.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart' show CircleAvatar;
import 'package:pixez/constants.dart';
import 'package:pixez/custom_icon.dart';
import 'package:pixez/er/fetcher.dart';
import 'package:pixez/er/leader.dart';
import 'package:pixez/er/prefer.dart';
import 'package:pixez/fluent/component/painter_avatar.dart';
import 'package:pixez/fluent/component/pixiv_image.dart';
import 'package:pixez/fluent/component/search_box/pixez_search_box.dart';
import 'package:pixez/fluent/navigation_framework.dart';
import 'package:pixez/fluent/page/Init/guide_page.dart';
import 'package:pixez/fluent/page/account/select/account_select_page.dart';
import 'package:pixez/fluent/page/follow/follow_list.dart';
import 'package:pixez/fluent/page/hello/new/illust/new_illust_page.dart';
import 'package:pixez/fluent/page/hello/ranking/rank_page.dart';
import 'package:pixez/fluent/page/hello/recom/recom_spotlight_page.dart';
import 'package:pixez/fluent/page/hello/setting/setting_page.dart';
import 'package:pixez/fluent/page/login/login_page.dart';
import 'package:pixez/fluent/page/novel/bookmark/novel_bookmark_page.dart';
import 'package:pixez/fluent/page/novel/history/novel_history_page.dart';
import 'package:pixez/fluent/page/novel/new/novel_new_list.dart';
import 'package:pixez/fluent/page/novel/new/novel_watch_list.dart';
import 'package:pixez/fluent/page/novel/rank/novel_rank_page.dart';
import 'package:pixez/fluent/page/novel/recom/novel_recom_page.dart';
import 'package:pixez/fluent/page/preview/preview_page.dart';
import 'package:pixez/fluent/page/user/bookmark/bookmark_page.dart';
import 'package:pixez/fluent/page/user/users_page.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/models/account.dart';
import 'package:pixez/store/account_store.dart';
import 'package:pixez/store/save_store.dart';
import 'package:pixez/store/user_setting.dart';

class FluentHelloPage extends ConsumerStatefulWidget {
  @override
  ConsumerState<FluentHelloPage> createState() => _FluentHelloPageState();

  const FluentHelloPage({super.key});
}

class _FluentHelloPageState extends ConsumerState<FluentHelloPage> {
  final BookmarkPageMethodRelay relay = BookmarkPageMethodRelay();
  bool hideEmail = true;

  @override
  void initState() {
    Constants.type = 0;
    super.initState();
    ref.read(fetcherProvider).context = context;
    final saveStore = ref.read(saveStoreProvider);
    saveStore.ctx = this.context;
    saveStore.saveStream.listen(saveStore.listenBehavior);

    // 跳转到初始化指南页
    if (Prefer.getInt('language_num') == null) {
      Navigator.of(context)
          .pushReplacement(FluentPageRoute(builder: (context) => GuidePage()));
    }
  }

  @override
  Widget build(BuildContext context) {
    final initIndex = ref.watch(
      userSettingProvider.select((s) => s.fluentWelcomePageIndex),
    );
    final account = ref.watch(accountStoreProvider).now;
    final isTop = ref.watch(userSettingProvider.select((s) => s.isTopMode));
    final showNovelInNav =
        ref.watch(userSettingProvider.select((s) => s.novelInNav));
    // Pixiv UWP 样式
    return NavigationFramework(
      initIndex: initIndex,
      defaultTitle: const Text('PixEz'),
      displayMode: isTop ? PaneDisplayMode.top : PaneDisplayMode.auto,
      header: isTop ? null : _buildHeader(account != null),
      autoSuggestBox: PixEzSearchBox(),
      items: [
        PaneItem(
          icon: const Icon(FluentIcons.home),
          title: Text(I18n.of(context).home),
          body: account != null ? RecomSpolightPage() : PreviewPage(),
        ),
        PaneItem(
          icon: const Icon(CustomIcons.leaderboard),
          title: Text(I18n.of(context).rank),
          body: RankPage(),
        ),
        PaneItemExpander(
          icon: const Icon(FluentIcons.bookmarks),
          title: Text(I18n.of(context).quick_view),
          items: [
            PaneItem(
              icon: const Icon(FluentIcons.news),
              title: Text(I18n.of(context).news),
              body: account != null ? const NewIllustPage() : PreviewPage(),
            ),
            PaneItem(
              icon: const Icon(FluentIcons.bookmarks),
              title: Text(I18n.of(context).bookmark),
              body: account != null
                  ? BookmarkPage(
                      relay: relay,
                      isNested: false,
                      id: int.parse(account.userId),
                    )
                  : PreviewPage(),
            ),
            PaneItem(
              icon: const Icon(FluentIcons.follow_user),
              title: Text(I18n.of(context).followed),
              body: account != null
                  ? FollowList(id: int.parse(account.userId))
                  : PreviewPage(),
            ),
          ],
        ),
        if (showNovelInNav && account != null)
          ..._buildNovelNavItems(context, account),
      ],
      footerItems: [
        PaneItem(
          icon: const Icon(FluentIcons.settings),
          title: Text(I18n.of(context).setting),
          body: const SettingPage(),
        ),
        if (isTop)
          PaneItem(
            icon: SizedBox(
              height: 24,
              width: 24,
              child: CircleAvatar(
                backgroundImage: PixivProvider.url(
                  account?.userImage ??
                      'https://s.pximg.net/common/images/no_profile.png',
                  preUrl: 'https://s.pximg.net/common/images/no_profile.png',
                ),
                radius: 100.0,
                backgroundColor: FluentTheme.of(context).accentColor,
              ),
            ),
            title: Text(account?.name ?? 'Account'),
            body: account != null
                ? UsersPage(id: int.parse(account.userId))
                : LoginPage(),
          ),
      ],
    );
  }

  List<NavigationPaneItem> _buildNovelNavItems(
    BuildContext context,
    AccountPersist account,
  ) {
    final i18n = I18n.of(context);
    return [
      PaneItemSeparator(),
      PaneItemExpander(
        icon: const Icon(FluentIcons.plain_text),
        title: Text(i18n.novel),
        items: [
          _buildNovelPaneItem(
            icon: FluentIcons.home,
            title: i18n.recommend,
            body: NovelRecomPage(),
          ),
          _buildNovelPaneItem(
            icon: FluentIcons.trophy,
            title: i18n.rank,
            body: NovelRankPage(),
          ),
          _buildNovelPaneItem(
            icon: FluentIcons.news,
            title: i18n.news,
            body: const NovelNewList(),
          ),
          _buildNovelPaneItem(
            icon: FluentIcons.bookmarks,
            title: i18n.bookmark,
            body: NovelBookmarkPage(),
          ),
          _buildNovelPaneItem(
            icon: FluentIcons.reading_mode,
            title: i18n.watchlist,
            body: const NovelWatchList(),
          ),
          _buildNovelPaneItem(
            icon: FluentIcons.follow_user,
            title: i18n.follow,
            body: FollowList(id: int.parse(account.userId), isNovel: true),
          ),
          _buildNovelPaneItem(
            icon: FluentIcons.history,
            title: i18n.history,
            body: NovelHistory(),
          ),
        ],
      ),
    ];
  }

  PaneItem _buildNovelPaneItem({
    required IconData icon,
    required String title,
    required Widget body,
  }) {
    return PaneItem(
      icon: Icon(icon),
      title: Text(title),
      body: body,
    );
  }

  Widget _buildHeader(bool isLogin) {
    final account = ref.watch(accountStoreProvider).now;
    return Container(
      margin: const EdgeInsets.only(bottom: 16.0),
      child: isLogin
          ? IconButton(
              icon: Row(
                children: [
                  PainterAvatar(
                    url: account!.userImage,
                    id: int.parse(account.userId),
                    size: const Size(64, 64),
                  ),
                  Container(
                    margin: const EdgeInsets.only(left: 8.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          account.name,
                          style: FluentTheme.of(context).typography.title,
                        ),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Text(
                              hideEmail
                                  ? account.hiddenEmail()
                                  : account.mailAddress,
                              style: FluentTheme.of(context).typography.caption,
                            ),
                            SizedBox(width: 6),
                            HyperlinkButton(
                              onPressed: () =>
                                  setState(() => hideEmail = !hideEmail),
                              child: Text(
                                hideEmail
                                    ? I18n.of(context).reveal
                                    : I18n.of(context).hide,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              onPressed: () {
                showDialog(
                  context: context,
                  builder: (context) => AccountSelectPage(),
                  useRootNavigator: false,
                );
              },
            )
          : Tooltip(
              message: I18n.of(context).login,
              child: IconButton(
                icon: Row(
                  children: [
                    Image.asset(
                      'assets/images/icon.png',
                      height: 64,
                      width: 64,
                    ),
                    Container(
                      margin: const EdgeInsets.only(left: 8.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            'PixEz',
                            style: FluentTheme.of(context).typography.title,
                          ),
                          Text(
                            'Your Favorite Pixiv Client!',
                            style: FluentTheme.of(context).typography.caption,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                onPressed: () {
                  Leader.push(
                    context,
                    LoginPage(),
                    icon: Icon(FluentIcons.signin),
                    title: Text(I18n.of(context).login),
                  );
                },
              ),
            ),
    );
  }
}
