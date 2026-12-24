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
import 'package:fluent_ui/fluent_ui.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:pixez/clipboard_plugin.dart';
import 'package:pixez/component/null_hero.dart';
import 'package:pixez/component/star_icon.dart';
import 'package:pixez/constants.dart';
import 'package:pixez/er/leader.dart';
import 'package:pixez/er/lprinter.dart';
import 'package:pixez/fluent/component/pixez_button.dart';
import 'package:pixez/fluent/component/pixiv_image.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/models/illust.dart';
import 'package:pixez/fluent/page/picture/illust_lighting_page.dart';
import 'package:pixez/fluent/page/picture/picture_list_page.dart';
import 'package:pixez/fluent/page/picture/tag_for_illust_page.dart';
import 'package:pixez/page/picture/illust_store.dart';
import 'package:pixez/store/save_store.dart';
import 'package:pixez/store/user_setting.dart';

import 'context_menu.dart';

class IllustCard extends ConsumerStatefulWidget {
  final Illusts illusts;
  final List<Illusts>? illustsList;
  final bool needToBan;

  /// Tag of the feed's [lightingStoreProvider] instance, used by
  /// [PictureListPage] to load the next page. Null when the card is shown
  /// outside a lighting feed (no "next page" support).
  final String? lightingStoreTag;

  IllustCard({
    required this.illusts,
    this.lightingStoreTag,
    this.illustsList,
    this.needToBan = false,
  });

  @override
  ConsumerState<IllustCard> createState() => _IllustCardState();
}

class _IllustCardState extends ConsumerState<IllustCard> {
  late String tag;

  IllustStoreProvider get _illustStoreProvider =>
      illustStoreProvider(widget.illusts.id, widget.illusts);

  @override
  void initState() {
    tag = this.hashCode.toString();
    super.initState();
  }

  @override
  Widget build(BuildContext context) {
    return ContextMenu(
      child: _build(context),
      items: [
        MenuFlyoutItem(
          leading: StarIcon(
            state: ref.watch(_illustStoreProvider.select((s) => s.state)),
          ),
          text: Text(I18n.of(context).bookmark),
          onPressed: () async {
            await _onStar();
          },
        ),
        if (ClipboardPlugin.supported)
          MenuFlyoutItem(
            leading: Icon(FluentIcons.copy),
            text: Text(I18n.of(context).copy),
            onPressed: () => ClipboardPlugin.copy(context, widget.illusts, 0),
          ),
        MenuFlyoutItem(
          leading: Icon(FluentIcons.save),
          text: Text(I18n.of(context).save),
          onPressed: () async {
            await _onSave();
          },
        ),
        MenuFlyoutItem(
          leading: Icon(FluentIcons.favorite_list),
          text: Text(I18n.of(context).favorited_tag),
          onPressed: () async {
            final result = await showDialog<dynamic>(
              context: context,
              builder: (context) => TagForIllustPage(id: widget.illusts.id),
            );
            if (result?.isNotEmpty ?? false) {
              LPrinter.d(result);
              String restrict = result['restrict'];
              List<String>? tags = result['tags'];
              ref
                  .read(_illustStoreProvider.notifier)
                  .star(restrict: restrict, tags: tags, force: true);
            }
          },
        ),
      ],
    );
  }

  Widget _build(BuildContext context) {
    final userSetting = ref.watch(userSettingProvider);
    if (userSetting.hIsNotAllow) {
      final iR18 = widget.illusts.tags.indexWhere(
        (I) => I.name.startsWith('R-18'),
      );
      if (iR18 != -1) {
        return PixEzButton(
          onPressed: () => _buildTap(context),
          child: Image.asset(Constants.no_h),
        );
      }
    }

    return _buildInkWell(context, userSetting);
  }

  _onSave() async {
    final userSetting = ref.read(userSettingProvider);
    if (userSetting.longPressSaveConfirm) {
      final result = await showDialog<bool>(
        context: context,
        builder: (context) {
          return ContentDialog(
            title: Text(I18n.of(context).save),
            content: Text(widget.illusts.title),
            actions: <Widget>[
              HyperlinkButton(
                child: Text(I18n.of(context).cancel),
                onPressed: () {
                  Navigator.of(context).pop(false);
                },
              ),
              HyperlinkButton(
                child: Text(I18n.of(context).ok),
                onPressed: () {
                  Navigator.of(context).pop(true);
                },
              ),
            ],
          );
        },
      );
      if (result != true) {
        return;
      }
    }
    ref.read(saveStoreProvider).saveImage(widget.illusts);
  }

  Future _buildTap(BuildContext context) {
    return Leader.push(
      context,
      PictureListPage(
        illustsList: widget.illustsList!,
        illusts: widget.illusts,
        lightingStoreTag: widget.lightingStoreTag,
        heroString: tag,
      ),
      icon: const Icon(FluentIcons.picture),
      title: Text(I18n.of(context).illust_id + ': ${widget.illusts.id}'),
    );
  }

  Widget cardText() {
    if (widget.illusts.type != "illust") {
      return Text(widget.illusts.type, style: TextStyle(color: Colors.white));
    }
    if (widget.illusts.metaPages.isNotEmpty) {
      return Text(
        widget.illusts.metaPages.length.toString(),
        style: TextStyle(color: Colors.white),
      );
    }
    return Text('');
  }

  Widget _buildPic(String tag, bool tooLong) {
    return tooLong
        ? NullHero(
            tag: tag,
            child: PixivImage(
              widget.illusts.imageUrls.squareMedium,
              fit: BoxFit.fitWidth,
            ),
          )
        : NullHero(
            tag: tag,
            child: PixivImage(
              widget.illusts.imageUrls.medium,
              fit: BoxFit.fitWidth,
            ),
          );
  }

  Widget _buildInkWell(BuildContext context, UserSettingState userSetting) {
    var tooLong =
        widget.illusts.height.toDouble() / widget.illusts.width.toDouble() > 3;
    var radio = (tooLong)
        ? 1.0
        : widget.illusts.width.toDouble() / widget.illusts.height.toDouble();
    return _buildAnimationWraper(
      context,
      Column(
        children: <Widget>[
          AspectRatio(
            aspectRatio: radio,
            child: Stack(
              children: [
                Positioned.fill(child: _buildPic(tag, tooLong)),
                Positioned(
                  top: 5.0,
                  right: 5.0,
                  child: Row(
                    children: [
                      if (userSetting.feedAIBadge &&
                          widget.illusts.illustAIType == 2)
                        _buildAIBadge(),
                      _buildVisibility(),
                    ],
                  ),
                ),
              ],
            ),
          ),
          _buildBottom(context),
        ],
      ),
    );
  }

  Widget _buildAIBadge() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.black,
        borderRadius: BorderRadius.all(Radius.circular(4.0)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 2.0, horizontal: 2.0),
        child: Text("AI", style: TextStyle(color: Colors.white)),
      ),
    );
  }

  Widget _buildAnimationWraper(BuildContext context, Widget child) {
    return PixEzButton(
      child: child,
      onPressed: () {
        _buildInkTap(context, tag);
      },
    );
  }

  Future _buildInkTap(BuildContext context, String heroTag) {
    Widget widget;
    if (this.widget.illustsList != null) {
      widget = PictureListPage(
        heroString: heroTag,
        illusts: this.widget.illusts,
        lightingStoreTag: this.widget.lightingStoreTag,
        illustsList: this.widget.illustsList!,
      );
    } else {
      widget = IllustLightingPage(
        id: this.widget.illusts.id,
        heroString: heroTag,
        illusts: this.widget.illusts,
      );
    }
    return Leader.push(
      context,
      widget,
      icon: Icon(FluentIcons.picture),
      title: Text(I18n.of(context).illust_id + ': ${this.widget.illusts.id}'),
    );
  }

  _onStar() async {
    final userSetting = ref.read(userSettingProvider);
    if (userSetting.saveAfterStar &&
        (ref.read(_illustStoreProvider).state == 0)) {
      ref.read(saveStoreProvider).saveImage(widget.illusts);
    }
    // TODO: 添加配置项 开关和过滤器
    final List<String>? tags;
    if (userSetting.autoTagWhenStar) {
      final filters = [RegExp(r"\d+users入り")];
      tags = widget.illusts.tags
          .map((tag) => tag.name)
          .where((tag) => !filters.any((regex) => regex.hasMatch(tag)))
          .toList();
    } else {
      tags = null;
    }

    bool success = await ref
        .read(_illustStoreProvider.notifier)
        .star(
          restrict: userSetting.defaultPrivateLike ? "private" : "public",
          tags: tags,
        );
    if (success && userSetting.followAfterStar) {
      bool followSuccess = await ref
          .read(_illustStoreProvider.notifier)
          .followAfterStar();
      if (followSuccess) {
        BotToast.showText(
          text: "${widget.illusts.user.name} ${I18n.of(context).followed}",
        );
      }
    }
  }

  Widget _buildBottom(BuildContext context) {
    return Container(
      color: FluentTheme.of(context).cardColor,
      child: Stack(
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.only(
              left: 8.0,
              right: 36.0,
              top: 4,
              bottom: 4,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.illusts.title,
                  maxLines: 1,
                  overflow: TextOverflow.clip,
                  style: FluentTheme.of(context).typography.bodyStrong,
                  strutStyle: StrutStyle(forceStrutHeight: true, leading: 0),
                ),
                Text(
                  widget.illusts.user.name,
                  maxLines: 1,
                  overflow: TextOverflow.clip,
                  style: FluentTheme.of(context).typography.body,
                  strutStyle: StrutStyle(forceStrutHeight: true, leading: 0),
                ),
              ],
            ),
          ),
          Align(
            alignment: Alignment.centerRight,
            child: GestureDetector(
              child: StarIcon(
                state: ref.watch(_illustStoreProvider.select((s) => s.state)),
              ),
              onTap: _onStar,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildVisibility() {
    return Visibility(
      visible:
          widget.illusts.type != "illust" ||
          widget.illusts.metaPages.isNotEmpty,
      child: Align(
        alignment: Alignment.topRight,
        child: Padding(
          padding: EdgeInsets.all(4.0),
          child: Container(
            child: Padding(
              padding: const EdgeInsets.symmetric(
                vertical: 2.0,
                horizontal: 2.0,
              ),
              child: cardText(),
            ),
            decoration: BoxDecoration(
              color: Colors.black,
              borderRadius: BorderRadius.all(Radius.circular(4.0)),
            ),
          ),
        ),
      ),
    );
  }
}
