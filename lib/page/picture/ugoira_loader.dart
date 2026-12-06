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

import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart' hide Image;
import 'package:pixez/component/pixiv_image.dart';
import 'package:pixez/component/ugoira_painter.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/models/illust.dart';
import 'package:pixez/page/picture/ugoira_store.dart';
import 'package:pixez/utils/haptic_util.dart';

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
        final maxWidth = constraints.maxWidth;
        final ugoiraState = ref.watch(ugoiraStoreProvider(widget.id));
        final store = ref.read(ugoiraStoreProvider(widget.id).notifier);
        double height =
            maxWidth *
            (widget.illusts.height.toDouble() /
                widget.illusts.width.toDouble());
        if (ugoiraState.status == UgoiraStatus.play) {
          return InkWell(
            onLongPress: () async {
              HapticUtil.heavy();
              final result = await showModalBottomSheet(
                context: context,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
                ),
                builder: (context) {
                  return SafeArea(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        ListTile(title: Text(I18n.of(context).encode_message)),
                        ListTile(
                          title: Text(I18n.of(context).encode),
                          onTap: () {
                            Navigator.of(context).pop('OK');
                          },
                        ),
                        ListTile(
                          title: Text(I18n.of(context).export),
                          onTap: () {
                            Navigator.of(context).pop('EXPORT');
                          },
                        ),
                        ListTile(
                          title: Text(I18n.of(context).cancel),
                          onTap: () {
                            Navigator.of(context).pop('SOURCE');
                          },
                        ),
                      ],
                    ),
                  );
                },
              );
              if (result == "OK") {
                await store.encodeGif(widget.illusts);
              } else if (result == "EXPORT") {
                await store.export(widget.illusts);
              }
            },
            child: UgoiraWidget(
              delay: ugoiraState
                  .ugoiraMetadataResponse!
                  .ugoiraMetadata
                  .frames
                  .first
                  .delay,
              ugoiraMetadataResponse: ugoiraState.ugoiraMetadataResponse!,
              size: Size(
                maxWidth,
                (widget.illusts.height.toDouble() /
                        widget.illusts.width.toDouble()) *
                    maxWidth,
              ),
              drawPools: ugoiraState.drawPool,
            ),
          );
        }
        if (ugoiraState.status == UgoiraStatus.progress)
          return Column(
            children: <Widget>[
              PixivImage(
                widget.illusts.imageUrls.medium,
                height: height,
                width: maxWidth,
                placeWidget: Container(height: height),
              ),
              LinearProgressIndicator(
                backgroundColor: Theme.of(context).cardColor,
                valueColor: AlwaysStoppedAnimation(
                  Theme.of(context).colorScheme.secondary,
                ),
                value: ugoiraState.count / ugoiraState.total,
              ),
            ],
          );
        return Container(
          height: height + 72.0,
          width: maxWidth,
          child: Stack(
            children: <Widget>[
              PixivImage(
                widget.illusts.imageUrls.medium,
                height: height,
                width: maxWidth,
                placeWidget: Container(height: height),
              ),
              Align(
                alignment: Alignment.bottomCenter,
                child: GestureDetector(
                  onTap: () {
                    store.downloadAndUnzip();
                  },
                  child: Container(
                    height: 72.0,
                    width: 72.0,
                    child: Icon(Icons.play_arrow),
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
