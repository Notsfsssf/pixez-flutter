import 'package:dio/dio.dart';
import 'package:easy_refresh/easy_refresh.dart';
import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:pixez/lighting/lighting_store.dart';
import 'package:pixez/models/user_preview.dart';
import 'package:pixez/network/api_client.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'painter_list_store.freezed.dart';
part 'painter_list_store.g.dart';

@freezed
abstract class PainterListState with _$PainterListState {
  const factory PainterListState({@Default([]) List<UserPreviews> users}) =
      _PainterListState;
}

@riverpod
class PainterListStore extends _$PainterListStore {
  FutureGet? _source;
  EasyRefreshController? controller;
  String? nextUrl;
  bool _lock = false;

  @override
  PainterListState build(String tag) {
    return const PainterListState();
  }

  Future<bool> bind(
    FutureGet source, {
    EasyRefreshController? controller,
  }) async {
    _source = source;
    this.controller = controller;
    return fetch();
  }

  Future<bool> fetch() async {
    final source = _source;
    if (_lock || source == null) return false;
    _lock = true;
    nextUrl = null;
    try {
      Response response = await source();
      if (!ref.mounted) return false;
      UserPreviewsResponse userPreviewsResponse = UserPreviewsResponse.fromJson(
        response.data,
      );
      nextUrl = userPreviewsResponse.next_url;
      final results = userPreviewsResponse.user_previews;
      state = state.copyWith(users: [...results]);
      controller?.finishRefresh(IndicatorResult.success);
      return true;
    } catch (e) {
      if (!ref.mounted) return false;
      controller?.finishRefresh(IndicatorResult.fail);
      return false;
    } finally {
      _lock = false;
    }
  }

  Future<bool> next() async {
    if (_lock) return false;
    _lock = true;
    try {
      if (nextUrl != null && nextUrl!.isNotEmpty) {
        try {
          Response response = await apiClient.getNext(nextUrl!);
          if (!ref.mounted) return false;
          UserPreviewsResponse userPreviewsResponse =
              UserPreviewsResponse.fromJson(response.data);
          nextUrl = userPreviewsResponse.next_url;
          final results = userPreviewsResponse.user_previews;
          state = state.copyWith(users: [...state.users, ...results]);
          controller?.finishLoad(IndicatorResult.success);
          return true;
        } catch (e) {
          if (!ref.mounted) return false;
          controller?.finishLoad(IndicatorResult.fail);
          return false;
        }
      } else {
        controller?.finishLoad(IndicatorResult.noMore);
        return true;
      }
    } finally {
      _lock = false;
    }
  }
}
