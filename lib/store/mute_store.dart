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

import 'dart:convert';
import 'dart:io';

import 'package:fluent_ui/fluent_ui.dart';
import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:pixez/er/prefer.dart';
import 'package:pixez/er/sharer.dart';
import 'package:pixez/models/ban_comment_persist.dart';
import 'package:pixez/models/ban_illust_id.dart';
import 'package:pixez/models/ban_tag.dart';
import 'package:pixez/models/ban_user_id.dart';
import 'package:pixez/models/comment_response.dart';
import 'package:pixez/file_service_plugin.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'mute_store.freezed.dart';
part 'mute_store.g.dart';

@freezed
abstract class MuteState with _$MuteState {
  const factory MuteState({
    @Default([]) List<BanUserIdPersist> banUserIds,
    @Default([]) List<BanTagPersist> banTags,
    @Default([]) List<BanIllustIdPersist> banillusts,
    @Default([]) List<BanCommentPersist> banComments,
    @Default(false) bool banAIIllust,
  }) = _MuteState;
}

@Riverpod(keepAlive: true)
class MuteStore extends _$MuteStore {
  BanIllustIdProvider banIllustIdProvider = BanIllustIdProvider();
  BanUserIdProvider banUserIdProvider = BanUserIdProvider();
  BanCommenProvider banCommentPersistProvider = BanCommenProvider();
  BanTagProvider banTagProvider = BanTagProvider();

  @override
  MuteState build() {
    return const MuteState();
  }

  Future<void> init() async {
    await Prefer.init();
    fetchBanAI();
    fetchBanUserIds();
    fetchBanIllusts();
    fetchBanTags();
  }

  Future<void> changeBanAI(bool value) async {
    await Prefer.setBool("ban_ai_illust", value);
    state = state.copyWith(banAIIllust: value);
  }

  Future<void> fetchBanAI() async {
    final result = Prefer.getBool("ban_ai_illust") ?? false;
    state = state.copyWith(banAIIllust: result);
  }

  Future<void> fetchBanUserIds() async {
    await banUserIdProvider.open();
    List<BanUserIdPersist> userids = await banUserIdProvider.getAllAccount();
    state = state.copyWith(banUserIds: userids);
  }

  Future<void> fetchBanComments() async {
    await banCommentPersistProvider.open();
    List<BanCommentPersist> userids =
        await banCommentPersistProvider.getAllAccount();
    state = state.copyWith(banComments: userids);
  }

  Future<void> insertBanUserId(String id, String name) async {
    await banUserIdProvider.open();
    await banUserIdProvider.insert(BanUserIdPersist()
      ..userId = id
      ..name = name);
    await fetchBanUserIds();
  }

  Future<void> deleteBanUserId(int id) async {
    await banUserIdProvider.open();
    await banUserIdProvider.delete(id);
    await fetchBanUserIds();
  }

  Future<void> fetchBanTags() async {
    await banTagProvider.open();
    var results = await banTagProvider.getAllAccount();
    state = state.copyWith(banTags: results);
  }

  Future<void> insertBanTag(BanTagPersist banTagsPersist) async {
    await banTagProvider.open();
    await banTagProvider.insert(banTagsPersist);
    await fetchBanTags();
  }

  Future<void> insertComment(Comment comment) async {
    await banCommentPersistProvider.open();
    await banCommentPersistProvider.insert(BanCommentPersist(
        commentId: comment.id?.toString() ?? "",
        name: comment.user?.name ?? ""));
    await fetchBanComments();
  }

  Future<void> deleteBanTag(int id) async {
    await banTagProvider.open();
    await banTagProvider.delete(id);
    await fetchBanTags();
  }

  Future<void> fetchBanIllusts() async {
    await banIllustIdProvider.open();
    var results = await banIllustIdProvider.getAllAccount();
    state = state.copyWith(banillusts: results);
  }

  Future<void> insertBanIllusts(BanIllustIdPersist banIllustIdPersist) async {
    await banIllustIdProvider.open();
    await banIllustIdProvider.insert(banIllustIdPersist);
    await fetchBanIllusts();
  }

  Future<void> deleteBanIllusts(int id) async {
    await banIllustIdProvider.open();
    await banIllustIdProvider.delete(id);
    await fetchBanIllusts();
  }

  Future<void> export(BuildContext context) async {
    await banUserIdProvider.open();
    await banIllustIdProvider.open();
    await banTagProvider.open();
    final banIllust = await banIllustIdProvider.getAllAccount();
    final banUser = await banUserIdProvider.getAllAccount();
    final banTag = await banTagProvider.getAllAccount();
    var entity = {
      "banillustid": banIllust,
      "banuserid": banUser,
      "bantag": banTag
    };
    final exportJson = jsonEncode(entity);
    final uint8List = utf8.encode(exportJson);
    // Windows 下文件名不能包含 ':'，否则会被识别为盘符(
    final timestamp = DateTime.now().toIso8601String().replaceAll(':', '-');
    final fileName = 'pixez_mute_$timestamp.json';
    if (Platform.isIOS) {
      await Sharer.exportUint8List(context, uint8List, fileName);
    } else {
      await FileServicePlugin.saveFileAs(
        data: uint8List,
        fileName: fileName,
        mimeType: 'application/json',
      );
    }
  }

  Future<void> importFile() async {
    final uri = await FileServicePlugin.pickFileBytes(
      mimeType: 'application/json',
      allowedExtensions: ['json'],
    );
    if (uri != null) {
      final data = utf8.decode(uri);
      final entity = jsonDecode(data);
      final banIllust = entity["banillustid"];
      final banUser = entity["banuserid"];
      final banTag = entity["bantag"];
      await banIllustIdProvider.open();
      await banUserIdProvider.open();
      await banTagProvider.open();
      if (banIllust is List) {
        await banIllustIdProvider.insertAll(
            banIllust.map((e) => BanIllustIdPersist.fromJson(e)).toList());
      }
      if (banUser is List) {
        await banUserIdProvider.insertAll(
            banUser.map((e) => BanUserIdPersist.fromJson(e)).toList());
      }
      if (banTag is List) {
        await banTagProvider
            .insertAll(banTag.map((e) => BanTagPersist.fromJson(e)).toList());
      }
      await fetchBanIllusts();
      await fetchBanUserIds();
      await fetchBanTags();
    }
  }
}
