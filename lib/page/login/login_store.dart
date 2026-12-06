import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:pixez/network/oauth_client.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'login_store.freezed.dart';
part 'login_store.g.dart';

@freezed
abstract class LoginState with _$LoginState {
  const factory LoginState({String? errorMessage}) = _LoginState;
}

@riverpod
class LoginStore extends _$LoginStore {
  final OAuthClient client = oAuthClient;

  @override
  LoginState build() {
    return const LoginState();
  }

  int bti(bool bool) {
    if (bool) {
      return 1;
    } else
      return 0;
  }

  /*  Future<bool> auth(String username, password, {String? deviceToken}) async {
    try {
      final response = await client.postAuthToken(username, password,
          deviceToken: deviceToken!);
      AccountResponse accountResponse =
          Account.fromJson(response.data).response;
      User user = accountResponse.user;
      AccountProvider accountProvider = new AccountProvider();
      await accountProvider.open();
      accountProvider.insert(AccountPersist()
        ..accessToken = accountResponse.accessToken
        ..passWord = password
        ..deviceToken = accountResponse.deviceToken
        ..refreshToken = accountResponse.refreshToken
        ..userImage = user.profileImageUrls.px170x170
        ..userId = user.id
        ..name = user.name
        ..isMailAuthorized = bti(user.isMailAuthorized)
        ..isPremium = bti(user.isPremium)
        ..mailAddress = user.mailAddress
        ..account = user.account
        ..xRestrict = user.xRestrict);
      return true;
    } on DioError catch (e) {
      if (e == null) {
        return false;
      }
      if (e.response != null && e.response!.data != null)
        state = state.copyWith(
            errorMessage:
                LoginErrorResponse.fromJson(e.response!.data).errors.system.message);
      else
        state = state.copyWith(errorMessage: e.message);
      return false;
    }
  }*/
}
