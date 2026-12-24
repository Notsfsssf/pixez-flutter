import 'package:dio/dio.dart';
import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:pixez/models/bookmark_detail.dart';
import 'package:pixez/network/api_client.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'tag_for_illust_store.freezed.dart';
part 'tag_for_illust_store.g.dart';

@freezed
abstract class TagForIllustState with _$TagForIllustState {
  const factory TagForIllustState({
    @Default([]) List<bool> checkList,
    @Default([]) List<TagsR> tags,
    @Default(false) bool isBookmarked,
    @Default("public") String restrict,
    String? errorMessage,
  }) = _TagForIllustState;
}

@riverpod
class TagForIllustStore extends _$TagForIllustStore {
  @override
  TagForIllustState build(int id) {
    return const TagForIllustState();
  }

  void setRestrict(bool value) {
    state = state.copyWith(restrict: value ? "public" : "private");
  }

  void insert(TagsR tagsR) {
    state = state.copyWith(
      tags: [tagsR, ...state.tags],
      checkList: [true, ...state.checkList],
    );
  }

  void check(int index, bool value) {
    final tags = [...state.tags];
    tags[index].isRegistered = value;
    final checkList = [...state.checkList];
    checkList[index] = value;
    state = state.copyWith(tags: tags, checkList: checkList);
  }

  Future<void> fetch() async {
    try {
      Response response = await apiClient.getIllustBookmarkDetail(id);
      if (!ref.mounted) return;
      BookMarkDetailResponse bookMarkDetailResponse =
          BookMarkDetailResponse.fromJson(response.data);
      final tags = bookMarkDetailResponse.bookmarkDetail.tags.toList();
      state = state.copyWith(
        checkList: [for (var i in tags) i.isRegistered], //这也太捉急了
        tags: tags,
        isBookmarked: bookMarkDetailResponse.bookmarkDetail.isBookmarked,
        restrict: bookMarkDetailResponse.bookmarkDetail.restrict,
        errorMessage: null,
      );
    } catch (e) {
      if (!ref.mounted) return;
      state = state.copyWith(errorMessage: "" + e.toString());
    }
  }

  void checkAll() {
    bool isAllChecked = state.checkList.every((element) => element);
    for (int i = 0; i < state.checkList.length; i++) {
      check(i, !isAllChecked);
    }
  }
}
