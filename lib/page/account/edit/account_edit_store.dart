import 'package:dio/dio.dart';
import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:pixez/network/account_client.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'account_edit_store.freezed.dart';
part 'account_edit_store.g.dart';

@freezed
abstract class AccountEditState with _$AccountEditState {
  const factory AccountEditState({String? errorString}) = _AccountEditState;
}

@riverpod
class AccountEditStore extends _$AccountEditStore {
  @override
  AccountEditState build() {
    return const AccountEditState();
  }

  Future<bool> fetch(
    String? newMailAddress,
    String? newPassword,
    String? oldPassword,
    String? newUserAccount,
  ) async {
    try {
      final client = AccountClient();
      var response = await client.accountEdit(
        newMailAddress: newMailAddress,
        newPassword: newPassword,
        currentPassword: oldPassword,
        newUserAccount: newUserAccount,
      );
      print(response.data);
      return true;
    } catch (e) {
      if (!ref.mounted) return false;
      if (e is DioException) {
        try {
          var a = e.response!.data['body']['validation_errors'].toString();
          state = state.copyWith(errorString: a);
        } catch (e) {
          state = state.copyWith(errorString: e.toString());
        }
      } else {
        state = state.copyWith(errorString: e.toString());
      }
      return false;
    }
  }
}
