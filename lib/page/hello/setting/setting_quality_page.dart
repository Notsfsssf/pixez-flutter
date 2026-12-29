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

import 'package:bot_toast/bot_toast.dart';
import 'package:material_ui/material_ui.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:pixez_app_widget/pixez_app_widget.dart';
import 'package:pixez/constants.dart';
import 'package:pixez/er/leader.dart';
import 'package:pixez/er/prefer.dart';
import 'package:pixez/er/updater.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/lighting/client_popular_sort.dart';
import 'package:pixez/page/about/languages.dart';
import 'package:pixez/page/hello/setting/copy_text_page.dart';
import 'package:pixez/page/hello/setting/setting_cross_adapter_page.dart';
import 'package:pixez/page/network/network_page.dart';
import 'package:pixez/page/platform/platform_page.dart';
import 'package:pixez/store/user_setting.dart';
import 'package:pixez/store/welcome_page_type.dart';
import 'package:pixez/utils/haptic_util.dart';
import 'package:url_launcher/url_launcher_string.dart';

class SettingQualityPage extends ConsumerStatefulWidget {
  @override
  _SettingQualityPageState createState() => _SettingQualityPageState();
}

class _SettingQualityPageState extends ConsumerState<SettingQualityPage>
    with TickerProviderStateMixin {
  final _typeList = ["recom", "rank", "follow_illust"];
  int _widgetTypeIndex = -1;

  @override
  void initState() {
    _initData();
    super.initState();
  }

  _initData() async {
    final type = await Prefer.getString("widget_illust_type") ?? "recom";
    int index = _typeList.indexOf(type);
    final normalizedType = index == -1 ? "recom" : type;
    if (index != -1) {
      setState(() {
        _widgetTypeIndex = index;
      });
    } else {
      setState(() {
        _widgetTypeIndex = 0;
      });
    }
    await _saveWidgetIllustType(normalizedType);
  }

  Future<void> _saveWidgetIllustType(String type) async {
    await Prefer.setString("widget_illust_type", type);
    try {
      await AppWidgetPlugin.setRecommendType(type);
    } catch (e) {}
  }

  String _welcomePageLabel(BuildContext context, WelcomePageType type) {
    switch (type) {
      case WelcomePageType.home:
        return I18n.of(context).home;
      case WelcomePageType.rank:
        return I18n.of(context).rank;
      case WelcomePageType.quickView:
        return I18n.of(context).quick_view;
      case WelcomePageType.search:
        return I18n.of(context).search;
      case WelcomePageType.setting:
        return I18n.of(context).setting;
      case WelcomePageType.news:
        return I18n.of(context).news;
      case WelcomePageType.bookmark:
        return I18n.of(context).bookmark;
      case WelcomePageType.followed:
        return I18n.of(context).followed;
    }
  }

  @override
  Widget build(BuildContext context) {
    final userSetting = ref.watch(userSettingProvider);
    return Scaffold(
      appBar: AppBar(title: Text(I18n.of(context).quality_setting)),
      body: Container(
        child: ListView(
          children: [
            if (Platform.isAndroid)
              ListTile(
                leading: Icon(Icons.android),
                trailing: const Icon(Icons.arrow_right),
                title: Text(I18n.of(context).platform_special_setting),
                subtitle: Text(
                  "For Android",
                  style: TextStyle(color: Colors.green),
                ),
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(builder: (context) => PlatformPage()),
                  );
                },
              ),
            ListTile(
              leading: const Icon(Icons.network_check),
              title: Text(I18n.of(context).network),
              trailing: const Icon(Icons.arrow_right),
              onTap: () => Leader.push(
                context,
                NetworkPage(automaticallyImplyLeading: true),
              ),
            ),
            ListTile(
              leading: const Icon(Icons.info_outline),
              title: Text(I18n.of(context).share_info_format),
              trailing: const Icon(Icons.arrow_right),
              onTap: () => Leader.push(context, CopyTextPage()),
            ),
            _buildLanguageSelect(userSetting),
            Divider(),
            ListTile(
              leading: const Icon(Icons.feed),
              title: Text(I18n.of(context).feed_preview_quality),
              trailing: SettingSelectMenu(
                index: userSetting.feedPreviewQuality,
                items: [
                  I18n.of(context).medium,
                  I18n.of(context).large,
                  I18n.of(context).source,
                ],
                onChange: (index) {
                  ref
                      .read(userSettingProvider.notifier)
                      .changeFeedPreviewQuality(index);
                },
              ),
            ),
            ListTile(
              leading: const Icon(Icons.local_fire_department),
              title: Text(I18n.of(context).popular_scan_depth),
              trailing: SettingSelectMenu(
                index: popularScanTargetPresets.indexOf(
                  userSetting.popularScanTargetCount,
                ),
                items: [
                  for (final target in popularScanTargetPresets)
                    target == popularScanUnlimited
                    ? I18n.of(context).popular_scan_unlimited
                    : target.toString(),
                ],
                onChange: (index) {
                  ref
                      .read(userSettingProvider.notifier)
                      .setPopularScanTargetCount(
                        popularScanTargetPresets[index],
                      );
                },
              ),
            ),
            ListTile(
              leading: const Icon(Icons.photo),
              title: Text(I18n.of(context).illustration_detail_page_quality),
              trailing: SettingSelectMenu(
                index: userSetting.pictureQuality,
                items: [
                  I18n.of(context).medium,
                  I18n.of(context).large,
                  I18n.of(context).source,
                ],
                onChange: (index) {
                  ref
                      .read(userSettingProvider.notifier)
                      .setPictureQuality(index);
                },
              ),
            ),
            ListTile(
              leading: const Icon(Icons.photo_album),
              title: Text(I18n.of(context).manga_detail_page_quality),
              trailing: SettingSelectMenu(
                index: userSetting.mangaQuality,
                items: [
                  I18n.of(context).medium,
                  I18n.of(context).large,
                  I18n.of(context).source,
                ],
                onChange: (index) {
                  ref.read(userSettingProvider.notifier).setMangaQuality(index);
                },
              ),
            ),
            ListTile(
              leading: const Icon(Icons.zoom_out_map),
              title: Text(I18n.of(context).large_preview_zoom_quality),
              trailing: SettingSelectMenu(
                index: userSetting.zoomQuality,
                items: [I18n.of(context).large, I18n.of(context).source],
                onChange: (index) {
                  ref.read(userSettingProvider.notifier).change(index);
                },
              ),
            ),
            ListTile(
              leading: const Icon(Icons.home),
              title: Text(I18n.of(context).welcome_page),
              trailing: SettingSelectMenu(
                index: userSetting.materialWelcomePageIndex,
                items: userSetting.materialWelcomePages
                    .map((type) => _welcomePageLabel(context, type))
                    .toList(),
                onChange: (index) {
                  ref
                      .read(userSettingProvider.notifier)
                      .setMaterialWelcomePageIndex(index);
                },
              ),
            ),
            ListTile(
              leading: const Icon(Icons.layers_outlined),
              title: Text(I18n.of(context).layout_mode),
              trailing: SettingSelectMenu(
                index: userSetting.padMode,
                items: ["V:H", "V:V", "H:H"],
                onChange: (index) {
                  ref.read(userSettingProvider.notifier).setPadMode(index);
                },
              ),
            ),
            ListTile(
              leading: const Icon(Icons.stay_primary_portrait),
              title: Text(I18n.of(context).crosscount),
              trailing: SettingSelectMenu(
                index: userSetting.crossAdapt ? 3 : userSetting.crossCount - 2,
                items: ['2', '3', '4', "Adapt"],
                onChange: (index) async {
                  if (index == 3) {
                    await ref
                        .read(userSettingProvider.notifier)
                        .setCrossAdapt(true);
                    Leader.push(context, SettingCrossAdpaterPage(h: false));
                    return;
                  }
                  await ref
                      .read(userSettingProvider.notifier)
                      .setCrossAdapt(false);
                  await ref
                      .read(userSettingProvider.notifier)
                      .setCrossCount(index + 2);
                  BotToast.showText(text: I18n.of(context).need_to_restart_app);
                },
              ),
            ),
            ListTile(
              leading: const Icon(Icons.stay_primary_landscape),
              title: Text(I18n.of(context).crosscount),
              trailing: SettingSelectMenu(
                index: userSetting.hCrossAdapt
                    ? 3
                    : userSetting.hCrossCount - 2,
                items: ['2', '3', '4', "Adapt"],
                onChange: (index) async {
                  if (index == 3) {
                    await ref
                        .read(userSettingProvider.notifier)
                        .setHCrossAdapt(true);
                    Leader.push(context, SettingCrossAdpaterPage(h: true));
                    return;
                  }
                  await ref
                      .read(userSettingProvider.notifier)
                      .setHCrossAdapt(false);
                  ref
                      .read(userSettingProvider.notifier)
                      .setHCrossCount(index + 2);
                  BotToast.showText(text: I18n.of(context).need_to_restart_app);
                },
              ),
            ),
            ListTile(
              leading: const Icon(Icons.task),
              title: Text(I18n.of(context).max_download_task_running_count),
              trailing: SettingSelectMenu(
                index: userSetting.maxRunningTask - 1,
                items: [
                  ...List<String>.generate(10, (i) => "${i + 1}").toList(),
                ],
                onChange: (index) {
                  ref
                      .read(userSettingProvider.notifier)
                      .setMaxRunningTask(index + 1);
                },
              ),
            ),
            if (_widgetTypeIndex != -1)
              ListTile(
                leading: const Icon(Icons.widgets),
                title: Text(I18n.of(context).appwidget_recommend_type),
                trailing: SettingSelectMenu(
                  index: _widgetTypeIndex,
                  items: [
                    I18n.of(context).recommend,
                    I18n.of(context).rank,
                    I18n.of(context).news,
                  ],
                  onChange: (index) async {
                    final type = _typeList[index];
                    setState(() {
                      _widgetTypeIndex = index;
                    });
                    await _saveWidgetIllustType(type);
                  },
                ),
              ),
            Divider(),
            SwitchListTile(
              value: userSetting.isBangs,
              title: Text(I18n.of(context).special_shaped_screen),
              onChanged: (value) async {
                HapticUtil.light();
                ref.read(userSettingProvider.notifier).setIsBangs(value);
              },
            ),
            SwitchListTile(
              value: userSetting.longPressSaveConfirm,
              title: Text(I18n.of(context).long_press_save_confirm),
              onChanged: (value) async {
                HapticUtil.light();
                ref
                    .read(userSettingProvider.notifier)
                    .setLongPressSaveConfirm(value);
              },
            ),
            SwitchListTile(
              value: userSetting.hIsNotAllow,
              title: Text('H是不行的！'),
              onChanged: (value) async {
                HapticUtil.light();
                if (!value) BotToast.showText(text: 'H是可以的！(ˉ﹃ˉ)');
                ref.read(userSettingProvider.notifier).setHIsNotAllow(value);
              },
            ),
            SwitchListTile(
              value: userSetting.isReturnAgainToExit,
              title: Text(I18n.of(context).return_again_to_exit),
              onChanged: (value) async {
                HapticUtil.light();
                ref
                    .read(userSettingProvider.notifier)
                    .setIsReturnAgainToExit(value);
              },
            ),
            SwitchListTile(
              value: userSetting.swipeChangeArtwork,
              title: Text(I18n.of(context).swipe_to_switch_artworks),
              onChanged: (value) async {
                HapticUtil.light();
                ref
                    .read(userSettingProvider.notifier)
                    .setSwipeChangeArtwork(value);
              },
            ),
            if (Platform.isAndroid || Platform.isIOS)
              SwitchListTile(
                value: userSetting.hapticFeedback,
                title: Text(I18n.of(context).haptic_feedback),
                onChanged: (value) async {
                  if (value) HapticUtil.light(force: true);
                  ref
                      .read(userSettingProvider.notifier)
                      .setHapticFeedback(value);
                },
              ),
            if (Platform.isAndroid || Platform.isIOS)
              SwitchListTile(
                value: userSetting.nsfwMask,
                title: Text(
                  Platform.isIOS
                      ? I18n.of(context).recent_screen_mask
                      : I18n.of(context).secure_window,
                ),
                onChanged: (value) async {
                  HapticUtil.light();
                  ref.read(userSettingProvider.notifier).changeNsfwMask(value);
                },
              ),
            if (!Platform.isIOS)
              SwitchListTile(
                value: userSetting.useSaunceNaoWebview,
                title: Text(I18n.of(context).open_saucenao_using_webview),
                onChanged: (value) async {
                  HapticUtil.light();
                  ref
                      .read(userSettingProvider.notifier)
                      .setUseSaunceNaoWebview(value);
                },
              ),
            SwitchListTile(
              value: userSetting.illustDetailSaveSkipLongPress,
              title: Text(I18n.of(context).illust_detail_save_skip_confirm),
              onChanged: (value) async {
                HapticUtil.light();
                ref
                    .read(userSettingProvider.notifier)
                    .setIllustDetailSaveSkipLongPress(value);
              },
            ),
            SwitchListTile(
              value: userSetting.feedAIBadge,
              title: Text(I18n.of(context).show_feed_ai_badge),
              onChanged: (value) async {
                HapticUtil.light();
                ref.read(userSettingProvider.notifier).setFeedAIBadge(value);
              },
            ),
            if (!Constants.isGooglePlay && !Platform.isIOS)
              SwitchListTile(
                value:
                    Updater.result == Result.yes &&
                    Updater.latestVersion != null &&
                    userSetting.ignoreUpdateVersion == Updater.latestVersion,
                title: Text(I18n.of(context).ignore_current_version_update),
                onChanged: (value) async {
                  HapticUtil.light();
                  if (value) {
                    if (Updater.latestVersion == null) {
                      await Updater.check();
                    }
                    if (Updater.result == Result.yes &&
                        Updater.latestVersion != null) {
                      await ref
                          .read(userSettingProvider.notifier)
                          .setIgnoreUpdateVersion(Updater.latestVersion);
                    }
                  } else {
                    await ref
                        .read(userSettingProvider.notifier)
                        .setIgnoreUpdateVersion(null);
                  }
                },
              ),
            Divider(),
            SwitchListTile(
              value: userSetting.followAfterStar,
              title: Text(I18n.of(context).follow_after_star),
              onChanged: (value) async {
                HapticUtil.light();
                ref
                    .read(userSettingProvider.notifier)
                    .setFollowAfterStar(value);
              },
            ),
            SwitchListTile(
              value: userSetting.defaultPrivateLike,
              title: Text(I18n.of(context).private_like_by_default),
              onChanged: (value) async {
                HapticUtil.light();
                ref
                    .read(userSettingProvider.notifier)
                    .setDefaultPrivateLike(value);
              },
            ),
            SwitchListTile(
              value: userSetting.saveAfterStar,
              title: Text(
                I18n.of(context).automatically_download_when_bookmarking,
              ),
              onChanged: (value) async {
                HapticUtil.light();
                ref.read(userSettingProvider.notifier).setSaveAfterStar(value);
              },
            ),
            SwitchListTile(
              value: userSetting.starAfterSave,
              title: Text(
                I18n.of(context).automatically_bookmark_when_downloading,
              ),
              onChanged: (value) async {
                HapticUtil.light();
                ref.read(userSettingProvider.notifier).setStarAfterSave(value);
              },
            ),
            SwitchListTile(
              value: userSetting.autoTagWhenStar,
              title: Text(I18n.of(context).automatically_tag_when_bookmarking),
              onChanged: (value) async {
                HapticUtil.light();
                ref
                    .read(userSettingProvider.notifier)
                    .setAutoTagWhenStar(value);
              },
            ),
            Divider(),
          ],
        ),
      ),
    );
  }

  Widget _buildLanguageSelect(UserSettingState userSetting) {
    return Container(
      child: Column(
        children: [
          ListTile(
            leading: Icon(Icons.translate),
            title: Text("Language"),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                SettingSelectMenu(
                  index: userSetting.languageNum,
                  items: [...Languages.map((e) => e.language).toList()],
                  onChange: (index) async {
                    await ref
                        .read(userSettingProvider.notifier)
                        .setLanguageNum(index);
                  },
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  Languages.map((e) => e.language)
                      .toList()[userSetting.languageNum],
                ),
                _buildLanguageTranlators(userSetting),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLanguageTranlators(UserSettingState userSetting) {
    final langsponsors = Languages[userSetting.languageNum].sponsors;
    return Row(
      children: [
        for (final langsponsor in langsponsors)
          InkWell(
            onTap: () {
              try {
                if (Platform.isAndroid && !Constants.isGooglePlay)
                  launchUrlString(langsponsor.uri);
              } catch (e) {}
            },
            child: Row(
              children: <Widget>[
                SizedBox(
                  child: CircleAvatar(
                    backgroundImage: NetworkImage(langsponsor.avatar),
                  ),
                  width: 30,
                  height: 30,
                ),
                Padding(
                  padding: const EdgeInsets.all(8.0),
                  child: Text(langsponsor.name),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class SettingSelectMenu extends StatefulWidget {
  final int index;
  final List<String> items;
  final FutureOr<void> Function(int) onChange;
  const SettingSelectMenu({
    super.key,
    required this.index,
    required this.items,
    required this.onChange,
  });

  @override
  State<SettingSelectMenu> createState() => _SettingSelectMenuState();
}

class _SettingSelectMenuState extends State<SettingSelectMenu> {
  int _index = 0;
  late List<String> _items;
  @override
  void initState() {
    _items = widget.items;
    _index = widget.index;
    super.initState();
  }

  @override
  void didUpdateWidget(covariant SettingSelectMenu oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.index != widget.index || oldWidget.items != widget.items) {
      setState(() {
        _index = widget.index;
        _items = widget.items;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8.0)),
      clipBehavior: Clip.antiAlias,
      elevation: 0.0,
      color: Theme.of(context).colorScheme.secondaryContainer,
      child: InkWell(
        onTap: () async {
          HapticUtil.selectionClick();
          final renderBox = context.findRenderObject() as RenderBox;
          var local = renderBox.localToGlobal(Offset.zero);
          var size = MediaQuery.of(context).size;
          final selected = await showMenu<int>(
            context: context,
            position: RelativeRect.fromLTRB(
              local.dx - 20,
              local.dy,
              local.dx + size.width - 20,
              size.height + local.dy,
            ),
            items: <PopupMenuEntry<int>>[
              for (int i = 0; i < _items.length; i++)
                if (i != _index)
                  PopupMenuItem(value: i, child: Text(_items[i])),
            ],
          );
          if (selected == null || selected == _index) {
            return;
          }
          setState(() {
            _index = selected;
          });
          await widget.onChange(selected);
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4.0, horizontal: 4.0),
          child: Container(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [SizedBox(width: 8.0), Text("${_items[_index]}")],
                ),
                Icon(Icons.arrow_drop_down),
              ],
            ),
            constraints: BoxConstraints(minWidth: 90),
          ),
        ),
      ),
    );
  }
}
