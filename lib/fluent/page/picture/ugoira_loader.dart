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

import 'package:fluent_ui/fluent_ui.dart' hide Image;
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:pixez/fluent/component/context_menu.dart';
import 'package:pixez/fluent/component/pixiv_image.dart';
import 'package:pixez/component/ugoira_painter.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/models/illust.dart';
import 'package:pixez/page/picture/ugoira_store.dart';

class UgoiraLoader extends ConsumerStatefulWidget {
  final int id;
  final Illusts illusts;

  const UgoiraLoader({Key? key, required this.id, required this.illusts})
    : super(key: key);

  @override
  ConsumerState<UgoiraLoader> createState() => _UgoiraLoaderState();
}

class _UgoiraLoaderState extends ConsumerState<UgoiraLoader> {
  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final ugoiraState = ref.watch(ugoiraStoreProvider(widget.id));
        final store = ref.read(ugoiraStoreProvider(widget.id).notifier);
        final illWidth = widget.illusts.width.toDouble();
        final illHeight = widget.illusts.height.toDouble();
        // 计算高度
        var width = constraints.maxWidth;
        var height = illHeight / illWidth * width;
        if (height > constraints.maxHeight) {
          // 高度超过限制 应改为计算宽度
          height = constraints.maxHeight;
          width = illWidth / illHeight * height;
        }

        if (ugoiraState.status == UgoiraStatus.play) {
          return ContextMenu(
            child: UgoiraWidget(
              delay: ugoiraState
                  .ugoiraMetadataResponse!
                  .ugoiraMetadata
                  .frames
                  .first
                  .delay,
              ugoiraMetadataResponse: ugoiraState.ugoiraMetadataResponse!,
              size: Size(width, height),
              drawPools: ugoiraState.drawPool,
            ),
            items: [
              MenuFlyoutItem(
                text: Text(I18n.of(context).encode_message),
                onPressed: null,
              ),
              MenuFlyoutSeparator(),
              MenuFlyoutItem(
                text: Text(I18n.of(context).encode),
                onPressed: () async {
                  await store.encodeGif(widget.illusts);
                },
              ),
              MenuFlyoutItem(
                text: Text(I18n.of(context).export),
                onPressed: () async {
                  await store.export(widget.illusts);
                },
              ),
            ],
          );
        }
        if (ugoiraState.status == UgoiraStatus.progress)
          return Column(
            children: <Widget>[
              PixivImage(widget.illusts.imageUrls.medium),
              ProgressBar(value: ugoiraState.count / ugoiraState.total),
            ],
          );
        return Container(
          height: height + 72.0,
          child: Stack(
            children: <Widget>[
              PixivImage(
                widget.illusts.imageUrls.medium,
                height: height,
                width: width,
                placeWidget: Container(height: height),
              ),
              Align(
                alignment: Alignment.bottomCenter,
                child: Container(
                  height: 72.0,
                  width: 72.0,
                  child: IconButton(
                    icon: Icon(FluentIcons.play),
                    onPressed: () {
                      store.downloadAndUnzip();
                    },
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
