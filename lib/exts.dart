/*
 * Copyright (C) 2020. by perol_notsf, All rights reserved
 *
 * This program is free software: you can redistribute it and/or modify it under
 * the terms of the GNU General Public License as published by the Free Software
 * Foundation, either version 3 of the License, or (at your option) any later version.
 *
 *  This program is distributed in the hope that it will be useful, but WITHOUT ANY
 *  WARRANTY; without even the implied warranty of MERCHANTABILITY or FITNESS
 *  FOR A PARTICULAR PURPOSE.  See the GNU General Public License for more details.
 *
 *  You should have received a copy of the GNU General Public License along with
 *  this program. If not, see <http://www.gnu.org/licenses/>.
 */
import 'package:intl/intl.dart';
import 'package:pixez/er/app_container.dart';
import 'package:pixez/er/pixiv_image_source.dart';
import 'package:pixez/models/ban_tag.dart';
import 'package:pixez/models/illust.dart';
import 'package:pixez/models/novel_recom_response.dart';
import 'package:pixez/store/account_store.dart';
import 'package:pixez/store/mute_store.dart';
import 'package:pixez/store/user_setting.dart';

extension HostExts on Uri {
  Uri toTureUri() {
    final userSetting = appContainer.read(userSettingProvider);
    return PixivImageSource.resolveUri(
      this,
      networkMode: userSetting.networkMode,
      pictureSource: userSetting.pictureSource,
    );
  }
}

extension TimeExts on String {
  String toShortTime() {
    try {
      var formatter = new DateFormat('yyyy-MM-dd HH:mm');
      return formatter.format(DateTime.parse(this).toLocal());
    } catch (e) {
      return this;
    }
  }

  String toTranslateText() {
    return this
        .replaceAll("</br>", "\n")
        .replaceAll("<br />", "\n")
        .replaceAll("<strong>", "")
        .replaceAll("</strong>", "")
        .replaceAll("<p>", "")
        .replaceAll("</p>", "");
  }

  String toLegal() {
    return this
        .replaceAll("/", "")
        .replaceAll("\\", "")
        .replaceAll(":", "")
        .replaceAll("*", "")
        .replaceAll("?", "")
        .replaceAll(">", "")
        .replaceAll("|", "")
        .replaceAll("<", "")
        .replaceAll('"', "")
        .replaceAll(RegExp(r'[\x00-\x1F\x7F]'), "");
  }
}

extension NovelExts on Novel {
  bool hateByUser() {
    final mute = appContainer.read(muteStoreProvider);
    for (var t in mute.banTags) {
      for (var f in this.tags) {
        if (t.isRegexMatch(f.name)) {
          return true;
        }
      }
      final allText = tags.map((e) => '#${e.name}').join('');
      if (t.isRegexMatch(allText)) {
        return true;
      }
    }
    for (var j in mute.banUserIds) {
      if (j.userId == this.user.id.toString()) {
        return true;
      }
    }
    for (var i in mute.banillusts)
      if (this.id == int.parse(i.illustId)) {
        return true;
      }
    return false;
  }
}

extension IllustExts on Illusts {
  String get commentCountText =>
      totalComments == null ? '' : '($totalComments)';
  bool hIsNotAllow() {
    if (appContainer.read(userSettingProvider).hIsNotAllow) {
      // x_restrict: 1 = R-18, 2 = R-18G
      if (xRestrict > 0) return true;
      if (tags.any((tag) => tag.name.startsWith('R-18'))) {
        return true;
      }
    }
    return false;
  }

  bool hateByUser({bool ai = false, bool includeR18Setting = false}) {
    final userSetting = appContainer.read(userSettingProvider);
    final mute = appContainer.read(muteStoreProvider);
    if (includeR18Setting) {
      if (userSetting.hIsNotAllow) {
        for (final tag in tags) {
          if (tag.name.startsWith('R-18')) return true;
        }
      }
    }
    if (mute.banAIIllust && illustAIType == 2 && !ai) {
      return true;
    }
    for (var t in mute.banTags) {
      for (var f in this.tags) {
        if (t.isRegexMatch(f.name)) {
          return true;
        }
      }
      final allText = tags.map((e) => '#${e.name}').join('');
      if (t.isRegexMatch(allText)) {
        return true;
      }
    }
    for (var j in mute.banUserIds) {
      if (j.userId == this.user.id.toString()) {
        return true;
      }
    }
    for (var i in mute.banillusts)
      if (this.id == int.parse(i.illustId)) {
        return true;
      }
    if (appContainer
            .read(accountStoreProvider)
            .now
            ?.mailAddress
            .toLowerCase()
            .contains("pxezfeedback@outlook.com") ==
        true) {
      if (sanityLevel > 4) return true;
    }
    return false;
  }
}
