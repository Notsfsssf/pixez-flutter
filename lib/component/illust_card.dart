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
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pixez/component/null_hero.dart';
import 'package:pixez/component/pixiv_image.dart';
import 'package:pixez/component/star_icon.dart';
import 'package:pixez/constants.dart';
import 'package:pixez/er/illust_cacher.dart';
import 'package:pixez/er/lprinter.dart';
import 'package:pixez/er/prefer.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/models/illust.dart';
import 'package:pixez/page/picture/illust_lighting_page.dart';
import 'package:pixez/page/picture/illust_store.dart';
import 'package:pixez/page/picture/picture_list_page.dart';
import 'package:pixez/page/picture/tag_for_illust_page.dart';
import 'package:pixez/page/series/illust_series_page.dart';
import 'package:pixez/store/save_store.dart';
import 'package:pixez/store/user_setting.dart';
import 'package:pixez/utils/haptic_util.dart';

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
    final userSetting = ref.watch(userSettingProvider);
    if (userSetting.hIsNotAllow)
      for (int i = 0; i < widget.illusts.tags.length; i++) {
        if (widget.illusts.tags[i].name.startsWith('R-18')) {
          return InkWell(
            onTap: () => _buildTap(context),
            onLongPress: () => _onLongPressSave(),
            child: Card(
              margin: EdgeInsets.all(8.0),
              elevation: 8.0,
              clipBehavior: Clip.antiAlias,
              shape: const RoundedRectangleBorder(
                borderRadius: BorderRadius.all(Radius.circular(8.0)),
              ),
              child: Image.asset(Constants.no_h),
            ),
          );
        }
      }
    return _buildInkWell(context, userSetting);
  }

  _onLongPressSave() async {
    HapticUtil.heavy();
    final userSetting = ref.read(userSettingProvider);
    if (userSetting.longPressSaveConfirm) {
      final result = await showDialog(
        context: context,
        builder: (context) {
          return AlertDialog(
            title: Text(I18n.of(context).save),
            content: Text(widget.illusts.title),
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
    ref.read(saveStoreProvider).saveImage(widget.illusts);
    if (userSetting.starAfterSave &&
        (ref.read(_illustStoreProvider).state == 0)) {
      bool success = await ref
          .read(_illustStoreProvider.notifier)
          .star(
            restrict: userSetting.defaultPrivateLike ? "private" : "public",
          );
      if (success && userSetting.followAfterStar) {
        await ref.read(_illustStoreProvider.notifier).followAfterStar();
      }
    }
  }

  Future _buildTap(BuildContext context) {
    return Navigator.of(context, rootNavigator: true).push(
      MaterialPageRoute(
        builder: (_) {
          return PictureListPage(
            illustsList: widget.illustsList!,
            illusts: widget.illusts,
            lightingStoreTag: widget.lightingStoreTag,
            heroString: tag,
          );
        },
      ),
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

  Widget _buildPic(String tag, bool tooLong, UserSettingState userSetting) {
    final url = switch (userSetting.feedPreviewQuality) {
      0 => widget.illusts.imageUrls.medium,
      1 => widget.illusts.imageUrls.large,
      2 =>
        widget.illusts.metaSinglePage?.originalImageUrl ??
            widget.illusts.metaPages[0].imageUrls!.original,
      _ => widget.illusts.imageUrls.medium,
    };
    final quality = IllustQualityExtension.fromValue(
      userSetting.feedPreviewQuality,
    );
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
              url,
              fit: BoxFit.fitWidth,
              cacheHeaderData: PixEzCacheHeaderData(key: tag, quality: quality),
            ),
          );
  }

  Widget _buildInkWell(BuildContext context, UserSettingState userSetting) {
    var tooLong =
        widget.illusts.height.toDouble() / widget.illusts.width.toDouble() > 3;
    var radio = (tooLong)
        ? 1.0
        : widget.illusts.width.toDouble() / widget.illusts.height.toDouble();
    return Card(
      margin: EdgeInsets.all(8.0),
      clipBehavior: Clip.antiAlias,
      color: Theme.of(context).colorScheme.surface,
      child: _buildAnimationWraper(
        context,
        Column(
          children: <Widget>[
            AspectRatio(
              aspectRatio: radio,
              child: Stack(
                children: [
                  Positioned.fill(child: _buildPic(tag, tooLong, userSetting)),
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
                  // Positioned(
                  //   top: 0,
                  //   left: 0,
                  //   child: CustomPaint(
                  //     size: Size(36, 36),
                  //     painter: TrianglePainter(),
                  //   ),
                  // ),
                ],
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildBottom(context),
                if (widget.illusts.series != null) ...[
                  GestureDetector(
                    onTap: () {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) =>
                              IllustSeriesPage(id: widget.illusts.series!.id),
                        ),
                      );
                    },
                    behavior: HitTestBehavior.opaque,
                    child: Container(
                      margin: EdgeInsets.only(left: 8, bottom: 4),
                      alignment: Alignment.centerLeft,
                      child: Text(
                        '${widget.illusts.series?.title ?? ''}',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAIBadge() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.black26,
        borderRadius: BorderRadius.all(Radius.circular(4.0)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 0.0, horizontal: 4.0),
        child: Text("AI", style: TextStyle(color: Colors.white)),
      ),
    );
  }

  Widget _buildAnimationWraper(BuildContext context, Widget child) {
    return InkWell(
      onLongPress: () {
        _buildLongPressToSaveHint();
      },
      onTap: () {
        _buildInkTap(context, tag);
      },
      child: child,
    );
  }

  _buildLongPressToSaveHint() async {
    if (Platform.isIOS) {
      final firstLongPress = await Prefer.getBool("first_long_press") ?? true;
      if (firstLongPress) {
        await Prefer.setBool("first_long_press", false);
        await showDialog(
          context: context,
          builder: (context) {
            return AlertDialog(
              title: Text('长按保存'),
              content: Text('长按卡片将会保存插画到相册'),
              actions: <Widget>[
                TextButton(
                  onPressed: () {
                    Navigator.of(context).pop();
                  },
                  child: Text(I18n.of(context).ok),
                ),
              ],
            );
          },
        );
      }
    }
    _onLongPressSave();
  }

  Future<void> _buildInkTap(BuildContext context, String heroTag) async {
    HapticUtil.selectionClick();
    await Navigator.of(context, rootNavigator: true).push(
      MaterialPageRoute(
        builder: (_) {
          if (widget.illustsList != null) {
            return PictureListPage(
              heroString: heroTag,
              illusts: widget.illusts,
              lightingStoreTag: widget.lightingStoreTag,
              illustsList: widget.illustsList!,
            );
          }
          return IllustLightingPage(
            id: widget.illusts.id,
            heroString: heroTag,
            illusts: widget.illusts,
          );
        },
      ),
    );
  }

  Widget _buildBottom(BuildContext context) {
    return Container(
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
                  style: Theme.of(context).textTheme.bodyMedium,
                  strutStyle: StrutStyle(forceStrutHeight: true, leading: 0),
                ),
                Text(
                  widget.illusts.user.name,
                  maxLines: 1,
                  overflow: TextOverflow.clip,
                  style: Theme.of(context).textTheme.bodySmall,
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
              onLongPress: () async {
                HapticUtil.heavy();
                final result = await showModalBottomSheet(
                  context: context,
                  clipBehavior: Clip.hardEdge,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.vertical(
                      top: Radius.circular(16),
                    ),
                  ),
                  constraints: BoxConstraints.expand(
                    height: MediaQuery.of(context).size.height * .618,
                  ),
                  isScrollControlled: true,
                  builder: (_) => TagForIllustPage(id: widget.illusts.id),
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
          ),
        ],
      ),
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
                vertical: 0.0,
                horizontal: 4.0,
              ),
              child: cardText(),
            ),
            decoration: BoxDecoration(
              color: Colors.black26,
              borderRadius: BorderRadius.all(Radius.circular(4.0)),
            ),
          ),
        ),
      ),
    );
  }
}

class TrianglePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    var paint = Paint()
      ..color = Colors.yellow
      ..style = PaintingStyle.fill;

    var path = Path();
    path.moveTo(0, 0);
    path.lineTo(size.width, 0);
    path.lineTo(0, size.height);
    path.lineTo(0, 0);
    path.close();

    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(CustomPainter oldDelegate) {
    return false;
  }
}
