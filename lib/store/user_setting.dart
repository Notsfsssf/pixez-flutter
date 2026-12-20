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

import 'dart:io';
import 'dart:math';

import 'package:flutter_displaymode/flutter_displaymode.dart';
import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pixez/component/picker/utils.dart';
import 'package:pixez/component/pixiv_image.dart';
import 'package:pixez/constants.dart';
import 'package:pixez/er/app_container.dart';
import 'package:pixez/er/fetcher.dart';
import 'package:pixez/er/hoster.dart';
import 'package:pixez/er/pixiv_image_source.dart';
import 'package:pixez/er/prefer.dart';
import 'package:pixez/lighting/client_popular_sort.dart';
import 'package:pixez/models/illust.dart';
import 'package:pixez/network/api_client.dart';
import 'package:pixez/network/network_mode.dart';
import 'package:pixez/network/oauth_client.dart';
import 'package:pixez/network/pixez_network_settings.dart';
import 'package:pixez/page/about/languages.dart';
import 'package:pixez/page/splash/splash_store.dart';
import 'package:pixez/store/welcome_page_type.dart';
import 'package:pixez/utils/tray_manager_helper.dart';
import 'package:pixez_secure/pixez_secure.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:shared_preferences/shared_preferences.dart';

part 'user_setting.freezed.dart';
part 'user_setting.g.dart';

@freezed
abstract class UserSettingState with _$UserSettingState {
  const factory UserSettingState({
    @Default(true) bool minimizeOnExit,
    @Default(0) double dragStartX,
    @Default(false) bool illustDetailSaveSkipLongPress,
    @Default(100) int crossAdapterWidth,
    @Default(false) bool crossAdapt,
    @Default(100) int hCrossAdapterWidth,
    @Default(false) bool hCrossAdapt,
    @Default("title:{title}\npainter:{user_name}\nillust id:{illust_id}")
    String copyInfoText,
    @Default(true) bool animContainer,
    @Default(false) bool isClearOldFormatFile,
    @Default(false) bool isReturnAgainToExit,
    @Default(false) bool? isHelplessWay,
    @Default(0) int saveMode,
    @Default(false) bool isAMOLED,
    // fluent ui
    @Default(false) bool isTopMode,
    String? storePath,
    @Default(false) bool isBangs,
    @Default(0) int zoomQuality,
    @Default(0) int feedPreviewQuality,
    @Default(1000) int popularScanTargetCount,
    @Default(0) int pictureQuality,
    @Default(0) int mangaQuality,
    @Default(0) int languageNum,
    @Default(WelcomePageType.home) WelcomePageType welcomePageType,
    @Default(2) int crossCount,
    @Default(4) int hCrossCount,
    int? displayMode,
    @Default(NetworkMode.ech) NetworkMode networkMode,
    @Default(NetworkMode.ech) NetworkMode oauthNetworkMode,
    String? echLookupUrl,
    String? echLookupDomain,
    String? proxyUrl,
    @Default(false) bool singleFolder,
    @Default(false) bool overSanityLevelFolder,
    @Default(false) bool hIsNotAllow,
    @Default(false) bool followAfterStar,
    @Default(ImageHost) String pictureSource,
    @Default(16.0) double novelFontsize,
    @Default(Locale('en', 'US')) Locale locale,
    @Default(TextStyle()) TextStyle novelTextStyle,
    @Default(2) int maxRunningTask,
    @Default(false) bool nsfwMask,
    @Default(false) bool saveAfterStar,
    @Default(false) bool starAfterSave,
    @Default(0) int saveEffect,
    @Default(false) bool saveEffectEnable,
    @Default(0) int padMode,
    @Default(0) int fileNameEval,
    String? nameEval,
    @Default(false) bool defaultPrivateLike,
    @Default(false) bool longPressSaveConfirm,
    @Default(0) int imagePickerType,
    @Default(0) int themeInitState,
    @Default(false) bool swipeChangeArtwork,
    @Default(false) bool useSaunceNaoWebview,
    @Default("") String format,
    @Default(false) bool feedAIBadge,
    String? ignoreUpdateVersion,
    @Default(false) bool autoTagWhenStar,
    @Default(true) bool hapticFeedback,
    @Default(Color(0xFF42A5F5)) Color seedColor,
    @Default(true) bool useDynamicColor,
    @Default(ThemeMode.system) ThemeMode themeMode,
  }) = _UserSettingState;

  const UserSettingState._();

  bool get needsCompatibleDnsFetch => networkMode == NetworkMode.compat;

  List<WelcomePageType> get materialWelcomePages => materialWelcomePageTypes;

  WelcomePageType get materialWelcomePageType =>
      welcomePageType.normalizeFor(WelcomePagePlatform.material);

  int get materialWelcomePageIndex {
    return WelcomePagePlatform.material.indexOf(welcomePageType);
  }

  List<WelcomePageType> get fluentWelcomePages => fluentWelcomePageTypes;

  WelcomePageType get fluentWelcomePageType =>
      welcomePageType.normalizeFor(WelcomePagePlatform.fluent);

  int get fluentWelcomePageIndex {
    return WelcomePagePlatform.fluent.indexOf(welcomePageType);
  }
}

@Riverpod(keepAlive: true)
class UserSetting extends _$UserSetting {
  late SharedPreferences prefs;
  Future<void> _pendingNetworkSettings = Future<void>.value();
  static const String ZOOM_QUALITY_KEY = "zoom_quality";
  static const String FEED_PREVIEW_QUALITY = "feed_preview_quality";
  static const String POPULAR_SCAN_TARGET_COUNT_KEY =
      "popular_scan_target_count";
  static const String SINGLE_FOLDER_KEY = "single_folder";
  static const String SAVE_FORMAT_KEY = "save_format";
  static const String LANGUAGE_NUM_KEY = "language_num";
  static const String LEGACY_WELCOME_PAGE_NUM_KEY = "welcome_page_num";
  static const String WELCOME_PAGE_TYPE_KEY = "welcome_page_type";
  static const String WELCOME_PAGE_NUM_IOS_MIGRATION_KEY =
      "welcome_page_num_ios_migration_v2";
  static const String CROSS_COUNT_KEY = "cross_count";
  static const String H_CROSS_COUNT_KEY = "h_cross_count";
  static const String PICTURE_QUALITY_KEY = "picture_quality";
  static const String MANGA_QUALITY_KEY = "manga_quality";
  static const String IS_BANGS_KEY = "is_bangs";
  static const String IS_AMOLED_KEY = "is_amoled";
  static const String IS_TOPMODE_KEY = "is_top_mode";
  static const String STORE_PATH_KEY = "save_store";
  static const String PICTURE_SOURCE_KEY = "picture_source";
  static const String NETWORK_MODE_KEY = "network_mode";
  static const String API_NETWORK_MODE_KEY = "network_mode_app_api_pixiv_net";
  static const String OAUTH_NETWORK_MODE_KEY =
      "network_mode_oauth_secure_pixiv_net";
  static const String ECH_LOOKUP_DOMAIN_KEY = 'ech_lookup_domain';
  static const String ECH_LOOKUP_URL_KEY = 'ech_lookup_url';
  static const String PROXY_URL_KEY = 'proxy_url';
  static const String LEGACY_DISABLE_BYPASS_SNI_KEY = "disable_bypass_sni";
  static const String ISHELPLESSWAY_KEY = "is_helplessway";
  static const String THEME_MODE_KEY = "theme_mode";
  static const String SAVE_MODE_KEY = "save_mode";
  static const String NOVEL_FONT_SIZE_KEY = "novel_font_size";
  static const String IS_RETURN_AGAIN_TO_EXIT_KEY = "return_again_to_exit";
  static const String IS_CLEAR_OLD_FORMAT_FILE_KEY = "is_clear_old_format_file";
  static const String IS_FOLLOW_AFTER_STAR = "is_follow_after_star";
  static const String IS_OVER_SANITY_LEVEL_FOLDER =
      "is_over_sanity_level_folder";
  static const String MAX_RUNNING_TASK_KEY = "max_running_task";
  static const String NSFW_MASK_KEY = "nsfw_mask";
  static const String SAVE_AFTER_STAR = "save_after_star";
  static const String STAR_AFTER_SAVE = "star_after_save";
  static const String SAVE_EFFECT_KEY = "save_effect";
  static const String SAVE_EFFECT_ENABLE_KEY = "save_effect_enable";
  static const String PAD_MODE_KEY = "pad_mode";
  static const String COPY_INFO_TEXT_KEY = "copy_info_text";
  static const String NAME_EVAL_KEY = "name_eval";
  static const String CROSS_ADAPT_KEY = "cross_adapt";
  static const String CROSS_ADAPT_WIDTH_KEY = "cross_adapt_width";
  static const String H_CROSS_ADAPT_KEY = "h_cross_adapt";
  static const String H_CROSS_ADAPT_WIDTH_KEY = "h_cross_adapt_width";
  static const String DEFAULT_PRIVATE_LIKE_KEY = "default_private_like";
  static const String IMAGE_PICKER_TYPE_KEY = "image_picker_type_renew";
  static const String LONG_PRESS_SAVE_CONFIRM_KEY = "long_press_save_confirm";
  static const String USE_DYNAMIC_COLOR_KEY = "use_dynamic_color";
  static const String SEED_COLOR_KEY = "seed_color";
  static const String SWIPE_CHANGE_ARTWORK_KEY = "swipe_change_artwork";
  static const String USE_SAUNCE_NAO_WEBVIEW = "use_sauce_nao_webview";
  static const String FEED_AI_BADGE_KEY = "feed_ai_badge";
  static const String IGNORE_UPDATE_VERSION_KEY = "ignore_update_version";
  static const String ILLUST_DETAIL_SAVE_SKIP_LONG_PRESS_KEY =
      "illust_detail_save_skip_long_press";
  static const String DRAG_START_X_KEY = "drag_start_x";
  static const String AUTO_TAG_WHEN_STAR_KEY = "auto_tag_when_star";
  static const String HAPTIC_FEEDBACK_KEY = "haptic_feedback";
  static const String MINIMIZE_ON_EXIT_KEY = "minimize_on_exit";
  static const String intialFormat = "{illust_id}_p{part}";

  final languageList = Languages.map((e) => e.language).toList();
  List<Locale> iSupportedLocales = Languages.map((e) => e.locale).toList();

  @override
  UserSettingState build() => const UserSettingState();

  Future<void> setHapticFeedback(bool value) async {
    await prefs.setBool(HAPTIC_FEEDBACK_KEY, value);
    state = state.copyWith(hapticFeedback: value);
  }

  Future<void> setFeedAIBadge(bool value) async {
    await prefs.setBool(FEED_AI_BADGE_KEY, value);
    state = state.copyWith(feedAIBadge: value);
  }

  Future<void> setIgnoreUpdateVersion(String? value) async {
    if (value == null || value.isEmpty) {
      await prefs.remove(IGNORE_UPDATE_VERSION_KEY);
    } else {
      await prefs.setString(IGNORE_UPDATE_VERSION_KEY, value);
    }
    state = state.copyWith(ignoreUpdateVersion: value);
  }

  Future<void> setCrossAdapt(bool value) async {
    state = state.copyWith(crossAdapt: value);
    await prefs.setBool(CROSS_ADAPT_KEY, value);
  }

  Future<void> setCrossAdapterWidth(int value) async {
    state = state.copyWith(crossAdapterWidth: value);
  }

  Future<void> persisitCrossAdapterWidth(int value) async {
    await prefs.setInt(CROSS_ADAPT_WIDTH_KEY, value);
  }

  Future<void> setHCrossAdapt(bool value) async {
    state = state.copyWith(hCrossAdapt: value);
    await prefs.setBool(H_CROSS_ADAPT_KEY, value);
  }

  Future<void> setHCrossAdapterWidth(int value) async {
    state = state.copyWith(hCrossAdapterWidth: value);
  }

  Future<void> persisitHCrossAdapterWidth(int value) async {
    await prefs.setInt(H_CROSS_ADAPT_WIDTH_KEY, value);
  }

  Future<void> setNameEval(String value) async {
    await prefs.setString(NAME_EVAL_KEY, value);
    state = state.copyWith(nameEval: value);
  }

  Future<void> setIsClearnOldFormatFile(bool v) async {
    await prefs.setBool(IS_CLEAR_OLD_FORMAT_FILE_KEY, v);
    state = state.copyWith(isClearOldFormatFile: v);
  }

  Future<void> setOverSanityLevelFolder(bool v) async {
    await prefs.setBool(IS_OVER_SANITY_LEVEL_FOLDER, v);
    state = state.copyWith(overSanityLevelFolder: v);
  }

  Future<void> setIsReturnAgainToExit(bool value) async {
    await prefs.setBool(IS_RETURN_AGAIN_TO_EXIT_KEY, value);
    state = state.copyWith(isReturnAgainToExit: value);
  }

  Future<void> setStorePath(String path) async {
    await prefs.setString(STORE_PATH_KEY, path);
    state = state.copyWith(storePath: path);
  }

  Future<void> setFollowAfterStar(bool value) async {
    await prefs.setBool(IS_FOLLOW_AFTER_STAR, value);
    state = state.copyWith(followAfterStar: value);
  }

  Future<void> setFileNameEval(int value) async {
    await prefs.setInt("file_name_eval", value);
    state = state.copyWith(fileNameEval: value);
  }

  Future<void> setUseDynamicColor(bool value) async {
    await prefs.setBool(USE_DYNAMIC_COLOR_KEY, value);
    state = state.copyWith(useDynamicColor: value);
  }

  Future<void> setThemeMode(int themeMode) async {
    await prefs.setInt(THEME_MODE_KEY, themeMode);
    state = state.copyWith(themeMode: ThemeMode.values[themeMode]);
  }

  Future<void> setIsBangs(bool v) async {
    await prefs.setBool(IS_BANGS_KEY, v);
    state = state.copyWith(isBangs: v);
  }

  Future<void> setIsAMOLED(bool v) async {
    await prefs.setBool(IS_AMOLED_KEY, v);
    state = state.copyWith(isAMOLED: v);
  }

  Future<void> setIsTopMode(bool v) async {
    await prefs.setBool(IS_TOPMODE_KEY, v);
    state = state.copyWith(isTopMode: v);
  }

  Future<void> setDefaultPrivateLike(bool v) async {
    await prefs.setBool(DEFAULT_PRIVATE_LIKE_KEY, v);
    state = state.copyWith(defaultPrivateLike: v);
  }

  Future<void> setPictureSource(String value) {
    return _updateNetworkSettings(() async {
      if (!state.networkMode.allowsImageSource) return;
      final source = value.trim();
      if (!PixivImageSource.isValidSource(source)) {
        throw ArgumentError.value(value, 'value', 'Invalid image source');
      }
      final previous = state.pictureSource;
      final stored = prefs.getString(PICTURE_SOURCE_KEY);
      try {
        if (!await prefs.setString(PICTURE_SOURCE_KEY, source)) {
          throw StateError('Could not save the image source');
        }
        state = state.copyWith(pictureSource: source);
        await PixivImage.generatePixivCache();
      } catch (_) {
        state = state.copyWith(pictureSource: previous);
        if (stored == null) {
          await prefs.remove(PICTURE_SOURCE_KEY);
        } else {
          await prefs.setString(PICTURE_SOURCE_KEY, stored);
        }
        rethrow;
      }
      ref.read(splashStoreProvider.notifier).setHost(source);
      ref.read(fetcherProvider).reloadNetwork();
    });
  }

  Future<void> setSaveMode(int value) async {
    await prefs.setInt(SAVE_MODE_KEY, value);
    state = state.copyWith(saveMode: value);
  }

  Future<void> setMaxRunningTask(int value) async {
    await prefs.setInt(MAX_RUNNING_TASK_KEY, value);
    state = state.copyWith(maxRunningTask: value);
  }

  Future<void> setNovelFontsizeWithoutSave(double v) async {
    state = state.copyWith(
      novelFontsize: v,
      novelTextStyle: state.novelTextStyle.copyWith(fontSize: v),
    );
  }

  Future<void> setNovelFontsize(double v) async {
    await prefs.setDouble(NOVEL_FONT_SIZE_KEY, v);
    state = state.copyWith(
      novelFontsize: v,
      novelTextStyle: state.novelTextStyle.copyWith(fontSize: v),
    );
  }

  Future<void> setSwipeChangeArtwork(bool v) async {
    await prefs.setBool(SWIPE_CHANGE_ARTWORK_KEY, v);
    state = state.copyWith(swipeChangeArtwork: v);
  }

  Future<void> setUseSaunceNaoWebview(bool v) async {
    await prefs.setBool(USE_SAUNCE_NAO_WEBVIEW, v);
    state = state.copyWith(useSaunceNaoWebview: v);
  }

  Future<void> setIllustDetailSaveSkipLongPress(bool v) async {
    await prefs.setBool(ILLUST_DETAIL_SAVE_SKIP_LONG_PRESS_KEY, v);
    state = state.copyWith(illustDetailSaveSkipLongPress: v);
  }

  Future<void> setAutoTagWhenStar(bool v) async {
    await prefs.setBool(AUTO_TAG_WHEN_STAR_KEY, v);
    state = state.copyWith(autoTagWhenStar: v);
  }

  Future<void> askInit() async {
    prefs = await Prefer.getInstance();
    await _restoreWelcomePageType();
    int themeModeIndex = prefs.getInt(THEME_MODE_KEY) ?? 0;
    ThemeMode mode = ThemeMode.system;
    for (var i in ThemeMode.values) {
      if (i.index == themeModeIndex) {
        mode = i;
        break;
      }
    }
    final useDynamic = prefs.getBool(USE_DYNAMIC_COLOR_KEY) ?? true;
    Color seed = const Color(0xFF42A5F5);
    final colors = prefs.getInt(SEED_COLOR_KEY);
    if (colors != null) {
      try {
        seed = Color(colors);
      } catch (e) {
        print(e);
      }
    }
    final amoled = prefs.getBool(IS_AMOLED_KEY) ?? false;
    final topMode = prefs.getBool(IS_TOPMODE_KEY) ?? false;
    final langNum = prefs.getInt(LANGUAGE_NUM_KEY) ?? 0;
    await _restoreNetworkMode();
    ApiClient.Accept_Language = languageList[langNum];
    await _applyNetworkClients();
    apiClient.httpClient.options.headers[HttpHeaders.acceptLanguageHeader] =
        ApiClient.Accept_Language;
    final locale = iSupportedLocales[langNum];
    if (Platform.isWindows || Platform.isMacOS || Platform.isLinux) {
      TrayManagerHelper.instance.updateMenuLabels();
    }
    final crossAdaptValue = prefs.getBool(CROSS_ADAPT_KEY) ?? false;
    final hCrossAdaptValue = prefs.getBool(H_CROSS_ADAPT_KEY) ?? false;
    final crossAdapterV = prefs.getInt(CROSS_ADAPT_WIDTH_KEY) ?? 100;
    final hCrossAdapterV = prefs.getInt(H_CROSS_ADAPT_WIDTH_KEY) ?? 100;
    state = state.copyWith(
      themeMode: mode,
      useDynamicColor: useDynamic,
      seedColor: seed,
      isAMOLED: amoled,
      isTopMode: topMode,
      languageNum: langNum,
      locale: locale,
      crossAdapt: crossAdaptValue,
      hCrossAdapt: hCrossAdaptValue,
      crossAdapterWidth: min(2160, max(50, crossAdapterV)),
      hCrossAdapterWidth: min(2160, max(50, hCrossAdapterV)),
      crossCount: prefs.getInt(CROSS_COUNT_KEY) ?? 2,
      hCrossCount: prefs.getInt(H_CROSS_COUNT_KEY) ?? 4,
      feedAIBadge: prefs.getBool(FEED_AI_BADGE_KEY) ?? true,
      padMode: prefs.getInt(PAD_MODE_KEY) ?? 0,
    );
    await Hoster.initMap();
    ref.read(splashStoreProvider.notifier).setHost(state.pictureSource);
    state = state.copyWith(themeInitState: 1);
    appContainer.read(fetcherProvider).start(state.pictureSource);
  }

  Future<void> _applyNetworkClients({
    bool echOnly = false,
    bool force = false,
  }) async {
    if (!echOnly) await PixivImage.generatePixivCache();
    if (force || !echOnly || state.oauthNetworkMode == NetworkMode.ech) {
      await oAuthClient.createDioClient();
    }
    if (force || !echOnly || state.networkMode == NetworkMode.ech) {
      await apiClient.createDioClient();
    }
  }

  Future<void> _updateNetworkSettings(Future<void> Function() update) {
    final pending = _pendingNetworkSettings.then((_) => update());
    _pendingNetworkSettings = pending.then<void>(
      (_) {},
      onError: (Object error, StackTrace stackTrace) {},
    );
    return pending;
  }

  Future<void> _restoreNetworkMode() async {
    final migratedMode = _migratedNetworkModeFromLegacy();
    final networkMode = _restoreMode(API_NETWORK_MODE_KEY, migratedMode);
    final oauthNetworkMode = _restoreMode(OAUTH_NETWORK_MODE_KEY, migratedMode);
    final lookupUrl = prefs.getString(ECH_LOOKUP_URL_KEY);
    final echLookupUrl =
        lookupUrl != null && PixezNetworkSettings.isValidEchLookupUrl(lookupUrl)
        ? lookupUrl
        : null;
    final lookupDomain = prefs.getString(ECH_LOOKUP_DOMAIN_KEY);
    final proxy = prefs.getString(PROXY_URL_KEY)?.trim();
    final proxyUrl =
        proxy != null && PixezNetworkSettings.isValidProxyUrl(proxy)
        ? proxy
        : null;
    state = state.copyWith(
      networkMode: networkMode,
      oauthNetworkMode: oauthNetworkMode,
      pictureSource: _pictureSourceForMode(networkMode),
      echLookupUrl: echLookupUrl,
      echLookupDomain:
          lookupDomain != null &&
              PixezNetworkSettings.isValidEchLookupDomain(lookupDomain)
          ? lookupDomain
          : null,
      proxyUrl: proxyUrl,
    );
    await prefs.setString(API_NETWORK_MODE_KEY, networkMode.code);
    await prefs.setString(OAUTH_NETWORK_MODE_KEY, oauthNetworkMode.code);
    await prefs.remove(NETWORK_MODE_KEY);
    await prefs.remove(LEGACY_DISABLE_BYPASS_SNI_KEY);
  }

  String _pictureSourceForMode(NetworkMode mode) {
    if (!mode.allowsImageSource) return ImageHost;
    final source = prefs.getString(PICTURE_SOURCE_KEY)?.trim();
    // Older releases accepted URLs with a query or fragment and used just
    // their authority and path when rewriting images.
    return source != null && PixivImageSource.sourceHost(source) != null
        ? source
        : ImageHost;
  }

  NetworkMode _restoreMode(String key, NetworkMode fallback) {
    final storedMode = prefs.getString(key);
    if (storedMode != null && storedMode.isNotEmpty) {
      return NetworkMode.fromCode(storedMode);
    }
    return fallback;
  }

  NetworkMode _migratedNetworkModeFromLegacy() {
    final storedMode = prefs.getString(NETWORK_MODE_KEY);
    if (storedMode != null && storedMode.isNotEmpty) {
      final legacyMode = NetworkMode.fromCode(storedMode);
      return legacyMode == NetworkMode.standard
          ? NetworkMode.standard
          : NetworkMode.ech;
    }

    final legacyValue = prefs.getBool(LEGACY_DISABLE_BYPASS_SNI_KEY);
    return legacyValue == true ? NetworkMode.standard : NetworkMode.ech;
  }

  Future<void> _restoreWelcomePageType() async {
    final storedType = prefs.getString(WELCOME_PAGE_TYPE_KEY);
    if (storedType != null && storedType.isNotEmpty) {
      state = state.copyWith(
        welcomePageType: WelcomePageType.fromCode(storedType),
      );
      return;
    }

    final legacyValue = prefs.getInt(LEGACY_WELCOME_PAGE_NUM_KEY);
    final welcomePageType = welcomePageTypeFromLegacyIndex(
      legacyValue,
      legacyLayout: _legacyWelcomePageLayout(),
    );
    state = state.copyWith(welcomePageType: welcomePageType);
    await prefs.setString(WELCOME_PAGE_TYPE_KEY, welcomePageType.code);
    if (legacyValue != null) {
      await prefs.remove(LEGACY_WELCOME_PAGE_NUM_KEY);
    }
    await prefs.remove(WELCOME_PAGE_NUM_IOS_MIGRATION_KEY);
  }

  WelcomePageLegacyLayout _legacyWelcomePageLayout() {
    if (Constants.isFluent) {
      return WelcomePageLegacyLayout.fluent;
    }
    if (Platform.isIOS) {
      final hasMigrated = prefs.getBool(WELCOME_PAGE_NUM_IOS_MIGRATION_KEY);
      if (!(hasMigrated ?? false)) {
        return WelcomePageLegacyLayout.iosMaterialBeforeRankFix;
      }
    }
    return WelcomePageLegacyLayout.material;
  }

  Future<void> init() async {
    prefs = await Prefer.getInstance();
    final isHelplessWay = prefs.getBool(ISHELPLESSWAY_KEY);
    final saveMode =
        prefs.getInt(SAVE_MODE_KEY) ??
        (isHelplessWay == null ? 0 : (isHelplessWay ? 2 : 1));
    state = state.copyWith(
      zoomQuality: prefs.getInt(ZOOM_QUALITY_KEY) ?? 0,
      feedPreviewQuality: prefs.getInt(FEED_PREVIEW_QUALITY) ?? 0,
      popularScanTargetCount: normalizeScanTarget(
        prefs.getInt(POPULAR_SCAN_TARGET_COUNT_KEY),
      ),
      singleFolder: prefs.getBool(SINGLE_FOLDER_KEY) ?? false,
      displayMode: prefs.getInt('display_mode'),
      hIsNotAllow: prefs.getBool('h_is_not_allow') ?? false,
      pictureQuality: prefs.getInt(PICTURE_QUALITY_KEY) ?? 0,
      mangaQuality: prefs.getInt(MANGA_QUALITY_KEY) ?? 0,
      isBangs: prefs.getBool(IS_BANGS_KEY) ?? false,
      isHelplessWay: isHelplessWay,
      maxRunningTask: prefs.getInt(MAX_RUNNING_TASK_KEY) ?? 2,
      isReturnAgainToExit: prefs.getBool(IS_RETURN_AGAIN_TO_EXIT_KEY) ?? false,
      isClearOldFormatFile:
          prefs.getBool(IS_CLEAR_OLD_FORMAT_FILE_KEY) ?? false,
      overSanityLevelFolder:
          prefs.getBool(IS_OVER_SANITY_LEVEL_FOLDER) ?? false,
      followAfterStar: prefs.getBool(IS_FOLLOW_AFTER_STAR) ?? false,
      nsfwMask: prefs.getBool(NSFW_MASK_KEY) ?? false,
      saveAfterStar: prefs.getBool(SAVE_AFTER_STAR) ?? false,
      starAfterSave: prefs.getBool(STAR_AFTER_SAVE) ?? false,
      novelFontsize: prefs.getDouble(NOVEL_FONT_SIZE_KEY) ?? 16.0,
      saveMode: saveMode,
      saveEffect: prefs.getInt(SAVE_EFFECT_KEY) ?? 0,
      saveEffectEnable: prefs.getBool(SAVE_EFFECT_ENABLE_KEY) ?? false,
      copyInfoText: prefs.getString(COPY_INFO_TEXT_KEY) ?? state.copyInfoText,
      fileNameEval: prefs.getInt("file_name_eval") ?? 0,
      nameEval: prefs.getString(NAME_EVAL_KEY),
      defaultPrivateLike: prefs.getBool(DEFAULT_PRIVATE_LIKE_KEY) ?? false,
      longPressSaveConfirm: prefs.getBool(LONG_PRESS_SAVE_CONFIRM_KEY) ?? false,
      imagePickerType: prefs.getInt(IMAGE_PICKER_TYPE_KEY) ?? 0,
      swipeChangeArtwork: prefs.getBool(SWIPE_CHANGE_ARTWORK_KEY) ?? true,
      useSaunceNaoWebview: prefs.getBool(USE_SAUNCE_NAO_WEBVIEW) ?? false,
      dragStartX: prefs.getDouble(DRAG_START_X_KEY) ?? 0,
      autoTagWhenStar: prefs.getBool(AUTO_TAG_WHEN_STAR_KEY) ?? false,
      hapticFeedback: prefs.getBool(HAPTIC_FEEDBACK_KEY) ?? true,
      ignoreUpdateVersion: prefs.getString(IGNORE_UPDATE_VERSION_KEY),
      illustDetailSaveSkipLongPress:
          prefs.getBool(ILLUST_DETAIL_SAVE_SKIP_LONG_PRESS_KEY) ?? false,
      minimizeOnExit: prefs.getBool(MINIMIZE_ON_EXIT_KEY) ?? true,
      format: prefs.getString(SAVE_FORMAT_KEY) ?? state.format,
    );
    state = state.copyWith(
      novelTextStyle: state.novelTextStyle.copyWith(
        fontSize: state.novelFontsize,
      ),
    );
    if (Platform.isAndroid) {
      try {
        await SecurePlugin.configSecureWindow(state.nsfwMask);
        var modeList = await FlutterDisplayMode.supported;
        if (state.displayMode != null && modeList.length > state.displayMode!) {
          await FlutterDisplayMode.setPreferredMode(
            modeList[state.displayMode!],
          );
        }
      } catch (e) {}
    }
    final format = state.format;
    if (format.isEmpty) {
      state = state.copyWith(format: intialFormat);
    }
  }

  int toRealLanguageNum(int num) {
    switch (num) {
      case 1:
        return 2;
      case 2:
        return 3;
      case 3:
        return 1;
    }
    return num;
  }

  Future<void> setDragStartX(double value) async {
    state = state.copyWith(dragStartX: value);
    prefs.setDouble(DRAG_START_X_KEY, value);
  }

  Future<void> setImagePickerType(int value) async {
    await prefs.setInt(IMAGE_PICKER_TYPE_KEY, value);
    state = state.copyWith(imagePickerType: value);
  }

  bool imagePickerHasChoose() {
    return prefs.getInt(IMAGE_PICKER_TYPE_KEY) != null;
  }

  Future<void> setThemeData(Color data) async {
    await prefs.setInt(SEED_COLOR_KEY, data.toInt());
    state = state.copyWith(seedColor: data);
  }

  Future<void> setMangaQuality(int value) async {
    await prefs.setInt(MANGA_QUALITY_KEY, value);
    state = state.copyWith(mangaQuality: value);
  }

  Future<void> setPictureQuality(int value) async {
    await prefs.setInt(PICTURE_QUALITY_KEY, value);
    state = state.copyWith(pictureQuality: value);
  }

  Future<void> setCrossCount(int value) async {
    state = state.copyWith(crossCount: value);
    await prefs.setInt(CROSS_COUNT_KEY, value);
  }

  Future<void> setHCrossCount(int value) async {
    state = state.copyWith(hCrossCount: value);
    await prefs.setInt(H_CROSS_COUNT_KEY, value);
  }

  Future<void> setWelcomePageType(WelcomePageType value) async {
    await prefs.setString(WELCOME_PAGE_TYPE_KEY, value.code);
    await prefs.remove(LEGACY_WELCOME_PAGE_NUM_KEY);
    state = state.copyWith(welcomePageType: value);
  }

  Future<void> setMaterialWelcomePageIndex(int value) async {
    await setWelcomePageType(WelcomePagePlatform.material.typeAt(value));
  }

  Future<void> setFluentWelcomePageType(WelcomePageType value) async {
    await setWelcomePageType(value.normalizeFor(WelcomePagePlatform.fluent));
  }

  Future<void> setHIsNotAllow(bool value) async {
    await prefs.setBool('h_is_not_allow', value);
    state = state.copyWith(hIsNotAllow: value);
  }

  Future<void> setNetworkMode(NetworkMode value) async {
    await _updateNetworkSettings(() async {
      await prefs.setString(API_NETWORK_MODE_KEY, value.code);
      final source = _pictureSourceForMode(value);
      state = state.copyWith(networkMode: value, pictureSource: source);
      ref.read(splashStoreProvider.notifier).setHost(source);
      await _applyNetworkClients();
      appContainer.read(fetcherProvider).reloadNetwork();
    });
  }

  Future<void> setOAuthNetworkMode(NetworkMode value) async {
    await _updateNetworkSettings(() async {
      await prefs.setString(OAUTH_NETWORK_MODE_KEY, value.code);
      state = state.copyWith(oauthNetworkMode: value);
      await _applyNetworkClients();
    });
  }

  Future<void> setEchLookupUrl(String value) async {
    await _updateNetworkSettings(() async {
      final input = value.trim();
      final url =
          input.isEmpty || input == PixezNetworkSettings.defaultEchLookupUrl
          ? null
          : input;
      if (url == state.echLookupUrl) return;
      if (url != null && !PixezNetworkSettings.isValidEchLookupUrl(url)) {
        throw ArgumentError.value(value, 'value', 'Invalid ECH lookup URL');
      }
      final saved = url == null
          ? await prefs.remove(ECH_LOOKUP_URL_KEY)
          : await prefs.setString(ECH_LOOKUP_URL_KEY, url);
      if (!saved) {
        throw StateError('Could not save the ECH lookup URL');
      }
      state = state.copyWith(echLookupUrl: url);
      await _applyNetworkClients(echOnly: true);
    });
  }

  Future<void> setEchLookupDomain(String value) async {
    await _updateNetworkSettings(() async {
      final input = value.trim().toLowerCase();
      final domain =
          input.isEmpty || input == PixezNetworkSettings.defaultEchLookupDomain
          ? null
          : input;
      if (domain == state.echLookupDomain) return;
      if (domain != null &&
          !PixezNetworkSettings.isValidEchLookupDomain(domain)) {
        throw ArgumentError.value(value, 'value', 'Invalid ECH lookup domain');
      }
      final saved = domain == null
          ? await prefs.remove(ECH_LOOKUP_DOMAIN_KEY)
          : await prefs.setString(ECH_LOOKUP_DOMAIN_KEY, domain);
      if (!saved) throw StateError('Could not save the ECH lookup domain');
      state = state.copyWith(echLookupDomain: domain);
      await _applyNetworkClients(echOnly: true);
    });
  }

  Future<void> setProxyUrl(String value) async {
    await _updateNetworkSettings(() async {
      final input = value.trim();
      final url = input.isEmpty ? null : input;
      if (url == state.proxyUrl) return;
      if (url != null && !PixezNetworkSettings.isValidProxyUrl(url)) {
        throw ArgumentError.value(value, 'value', 'Invalid proxy URL');
      }
      final saved = url == null
          ? await prefs.remove(PROXY_URL_KEY)
          : await prefs.setString(PROXY_URL_KEY, url);
      if (!saved) {
        throw StateError('Could not save the proxy URL');
      }
      state = state.copyWith(proxyUrl: url);
      await _applyNetworkClients(force: true);
      appContainer.read(fetcherProvider).reloadNetwork();
    });
  }

  Future<void> setDisplayMode(int value) async {
    await prefs.setInt('display_mode', value);
    state = state.copyWith(displayMode: value);
  }

  Future<void> setSingleFolder(bool value) async {
    await prefs.setBool(SINGLE_FOLDER_KEY, value);
    state = state.copyWith(singleFolder: value);
  }

  Future<void> setLanguageNum(int value) async {
    await prefs.setInt(LANGUAGE_NUM_KEY, value);
    ApiClient.Accept_Language = languageList[value];
    apiClient.httpClient.options.headers[HttpHeaders.acceptLanguageHeader] =
        ApiClient.Accept_Language;
    state = state.copyWith(
      languageNum: value,
      locale: iSupportedLocales[value],
    );
    if (Platform.isWindows || Platform.isMacOS || Platform.isLinux) {
      TrayManagerHelper.instance.updateMenuLabels();
    }
  }

  Future<void> setFormat(String format) async {
    await prefs.setString(SAVE_FORMAT_KEY, format.trim());
    state = state.copyWith(format: format);
  }

  Future<void> change(int value) async {
    await prefs.setInt(ZOOM_QUALITY_KEY, value);
    state = state.copyWith(zoomQuality: value);
  }

  Future<void> changeFeedPreviewQuality(int value) async {
    await prefs.setInt(FEED_PREVIEW_QUALITY, value);
    state = state.copyWith(feedPreviewQuality: value);
  }

  Future<void> setPopularScanTargetCount(int value) async {
    await prefs.setInt(POPULAR_SCAN_TARGET_COUNT_KEY, value);
    state = state.copyWith(popularScanTargetCount: value);
  }

  Future<void> changeNsfwMask(bool value) async {
    await prefs.setBool(NSFW_MASK_KEY, value);
    state = state.copyWith(nsfwMask: value);
    await SecurePlugin.configSecureWindow(value);
  }

  Future<void> setSaveAfterStar(bool value) async {
    await prefs.setBool(SAVE_AFTER_STAR, value);
    state = state.copyWith(saveAfterStar: value);
  }

  Future<void> setStarAfterSave(bool value) async {
    await prefs.setBool(STAR_AFTER_SAVE, value);
    state = state.copyWith(starAfterSave: value);
  }

  Future<void> setSaveEffectEnable(bool value) async {
    await prefs.setBool(SAVE_EFFECT_ENABLE_KEY, value);
    state = state.copyWith(saveEffectEnable: value);
  }

  Future<void> setSaveEffect(int value) async {
    await prefs.setInt(SAVE_EFFECT_KEY, value);
    state = state.copyWith(saveEffect: value);
  }

  Future<void> setPadMode(int value) async {
    await prefs.setInt(PAD_MODE_KEY, value);
    state = state.copyWith(padMode: value);
  }

  Future<void> setAnimContainer(bool anim) async {
    state = state.copyWith(animContainer: anim);
  }

  Future<void> setCopyInfoText(String text) async {
    state = state.copyWith(copyInfoText: text);
    await prefs.setString(COPY_INFO_TEXT_KEY, text);
  }

  Future<void> setLongPressSaveConfirm(bool value) async {
    await prefs.setBool(LONG_PRESS_SAVE_CONFIRM_KEY, value);
    state = state.copyWith(longPressSaveConfirm: value);
  }

  Future<void> setMinimizeOnExit(bool value) async {
    state = state.copyWith(minimizeOnExit: value);
    await prefs.setBool(MINIMIZE_ON_EXIT_KEY, value);
  }

  String illustToShareInfoText(Illusts illusts) {
    final str = state.copyInfoText
        .replaceAll('{illust_id}', illusts.id.toString())
        .replaceAll("{user_name}", illusts.user.name)
        .replaceAll("{tags}", illusts.tags.map((e) => e.name).join(', '))
        .replaceAll("{user_id}", illusts.user.id.toString())
        .replaceAll("{title}", illusts.title);
    return str;
  }
}
