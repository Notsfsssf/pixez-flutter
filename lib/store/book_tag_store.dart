import 'dart:convert';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:pixez/er/prefer.dart';
import 'package:pixez/er/sharer.dart';
import 'package:pixez/models/export_tag_history_data.dart';
import 'package:pixez/file_service_plugin.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'book_tag_store.freezed.dart';
part 'book_tag_store.g.dart';

@freezed
abstract class BookTagState with _$BookTagState {
  const factory BookTagState({
    @Default([]) List<String> bookTagList,
  }) = _BookTagState;
}

@Riverpod(keepAlive: true)
class BookTagStore extends _$BookTagStore {
  static const BOOK_TAG_LIST = 'book_tag_list';
  static const EXPORT_TYPE = "book_tags";

  @override
  BookTagState build() {
    return const BookTagState();
  }

  Future<void> init() async {
    try {
      await Prefer.init();
      final bookList = Prefer.getStringList(BOOK_TAG_LIST) ?? [];
      state = state.copyWith(bookTagList: bookList);
    } catch (e) {}
  }

  Future<void> bookTag(String tag) async {
    if (state.bookTagList.contains(tag)) return;
    final list = [...state.bookTagList, tag];
    await Prefer.setStringList(BOOK_TAG_LIST, list);
    state = state.copyWith(bookTagList: list);
  }

  Future<void> unBookTag(String tag) async {
    final list = [...state.bookTagList]..remove(tag);
    await Prefer.setStringList(BOOK_TAG_LIST, list);
    state = state.copyWith(bookTagList: list);
  }

  Future<void> adjustBookTag(List<String> list) async {
    await Prefer.setStringList(BOOK_TAG_LIST, list);
    state = state.copyWith(bookTagList: list);
  }

  Future<void> reset() async {
    await Prefer.remove(BOOK_TAG_LIST);
    state = const BookTagState();
  }

  Future<void> importData() async {
    final result = await FileServicePlugin.pickFileBytes(
      mimeType: 'application/json',
      allowedExtensions: ['json'],
    );
    if (result == null) return;
    final json = utf8.decode(result);
    final decoder = JsonDecoder();
    final map = decoder.convert(json);
    final data = ExportData.fromJson(map);
    if (data.bookTags == null) return;
    final bookList = Prefer.getStringList(BOOK_TAG_LIST) ?? [];
    bookList.removeWhere((element) => data.bookTags!.contains(element));
    bookList.addAll(data.bookTags!);
    await Prefer.setStringList(BOOK_TAG_LIST, bookList);
    await init();
  }

  Future<void> exportData(BuildContext context) async {
    final exportData = ExportData(bookTags: state.bookTagList.toList());
    final uint8List = utf8.encode(jsonEncode(exportData));
    if (Platform.isIOS) {
      await Sharer.exportUint8List(context, uint8List, '${EXPORT_TYPE}.json');
    } else {
      await FileServicePlugin.saveFileAs(
        data: uint8List,
        fileName: '${EXPORT_TYPE}.json',
        mimeType: 'application/json',
      );
    }
  }
}
