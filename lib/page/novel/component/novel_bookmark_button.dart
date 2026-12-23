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
import 'package:material_ui/material_ui.dart';
import 'package:pixez/models/novel_recom_response.dart';
import 'package:pixez/network/api_client.dart';
import 'package:pixez/store/user_setting.dart';
import 'package:pixez/utils/haptic_util.dart';

class NovelBookmarkButton extends ConsumerStatefulWidget {
  final Novel novel;

  const NovelBookmarkButton({Key? key, required this.novel}) : super(key: key);

  @override
  _NovelBookmarkButtonState createState() => _NovelBookmarkButtonState();
}

class _NovelBookmarkButtonState extends ConsumerState<NovelBookmarkButton> {
  @override
  Widget build(BuildContext context) {
    return InkWell(
      onLongPress: () async {
        if (!widget.novel.isBookmarked) {
          try {
            await apiClient.postNovelBookmarkAdd(widget.novel.id, "private");
            HapticUtil.heavy();
            setState(() {
              widget.novel.isBookmarked = true;
            });
          } catch (e) {}
        } else {
          try {
            await apiClient.postNovelBookmarkDelete(widget.novel.id);
            HapticUtil.light();
            setState(() {
              widget.novel.isBookmarked = false;
            });
          } catch (e) {}
        }
      },
      child: IconButton(
        icon: widget.novel.isBookmarked
            ? Icon(
                Icons.bookmark,
                color: Theme.of(context).textTheme.bodySmall!.color,
              )
            : Icon(
                Icons.bookmark_border,
                color: Theme.of(context).textTheme.bodySmall!.color,
              ),
        onPressed: () async {
          if (!widget.novel.isBookmarked) {
            try {
              await apiClient.postNovelBookmarkAdd(
                widget.novel.id,
                ref.read(userSettingProvider).defaultPrivateLike
                    ? "private"
                    : "public",
              );
              HapticUtil.medium();
              setState(() {
                widget.novel.isBookmarked = true;
              });
            } catch (e) {}
          } else {
            try {
              await apiClient.postNovelBookmarkDelete(widget.novel.id);
              HapticUtil.light();
              setState(() {
                widget.novel.isBookmarked = false;
              });
            } catch (e) {}
          }
        },
      ),
    );
  }
}
