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

import 'package:material_ui/material_ui.dart';
import 'package:flutter_displaymode/flutter_displaymode.dart';
import 'package:mobx/mobx.dart';
import 'package:pixez/constants.dart';
import 'package:pixez/component/picker/utils.dart';
import 'package:pixez/component/pixiv_image.dart';
import 'package:pixez/er/hoster.dart';
import 'package:pixez/er/prefer.dart';
import 'package:pixez/main.dart';
import 'package:pixez/models/illust.dart';
import 'package:pixez/network/api_client.dart';
import 'package:pixez/network/network_mode.dart';
import 'package:pixez/network/oauth_client.dart';
import 'package:pixez/network/pixez_network_settings.dart';
import 'package:pixez/page/about/languages.dart';
import 'package:pixez_secure/pixez_secure.dart';
import 'package:pixez/store/welcome_page_type.dart';
import 'package:pixez/utils/tray_manager_helper.dart';
import 'package:shared_preferences/shared_preferences.dart';

part 'user_setting.g.dart';

class UserSetting = _UserSetting with _$UserSetting;

abstract class _UserSetting with Store {
  late SharedPreferences prefs;
  Future<void> _pendingNetworkSettings = Future<void>.value();
  static const String ZOOM_QUALITY_KEY = "zoom_quality";
  static const String FEED_PREVIEW_QUALITY = "feed_preview_quality";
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

  @observable
  bool minimizeOnExit = true;
  @observable
  double dragStartX = 0;
  @observable
  bool illustDetailSaveSkipLongPress = false;
  @observable
  int crossAdapterWidth = 100;
  @observable
  bool crossAdapt = false;
  @observable
  int hCrossAdapterWidth = 100;
  @observable
  bool hCrossAdapt = false;
  @observable
  String copyInfoText =
      "title:{title}\npainter:{user_name}\nillust id:{illust_id}";
  @observable
  bool animContainer = true;
  @observable
  bool isClearOldFormatFile = false;
  @observable
  bool isReturnAgainToExit = false;
  @observable
  bool? isHelplessWay = false;
  @observable
  int saveMode = 0;
  @observable
  bool isAMOLED = false;
  // fluent ui
  @observable
  bool isTopMode = false;
  @observable
  String? storePath = null;
  @observable
  bool isBangs = false;
  @observable
  int zoomQuality = 0;
  @observable
  int feedPreviewQuality = 0;
  @observable
  int pictureQuality = 0;
  @observable
  int mangaQuality = 0;
  @observable
  int languageNum = 0;
  @observable
  WelcomePageType welcomePageType = WelcomePageType.home;
  @observable
  int crossCount = 2;
  @observable
  int hCrossCount = 4;
  @observable
  int? displayMode;
  @observable
  NetworkMode networkMode = NetworkMode.ech;
  @observable
  NetworkMode oauthNetworkMode = NetworkMode.ech;
  @observable
  String? echLookupUrl;
  @observable
  String? proxyUrl;
  @observable
  bool singleFolder = false;
  @observable
  bool overSanityLevelFolder = false;
  @observable
  bool hIsNotAllow = false;
  @observable
  bool followAfterStar = false;
  @observable
  String? pictureSource = ImageHost;

  bool get needsCompatibleDnsFetch => networkMode == NetworkMode.compat;
  @observable
  double novelFontsize = 16.0;
  @observable
  dynamic locale = Locale('en', 'US'); //stupid mobx generator
  @observable
  TextStyle novelTextStyle = TextStyle();
  @observable
  int maxRunningTask = 2;
  @observable
  bool nsfwMask = false;
  @observable
  bool saveAfterStar = false;
  @observable
  bool starAfterSave = false;
  @observable
  int saveEffect = 0;
  @observable
  bool saveEffectEnable = false;
  @observable
  int padMode = 0;
  @observable
  int fileNameEval = 0;
  @observable
  String? nameEval;
  @observable
  bool defaultPrivateLike = false;
  @observable
  bool longPressSaveConfirm = false;
  @observable
  int imagePickerType = 0;
  @observable
  int themeInitState = 0;
  @observable
  bool swipeChangeArtwork = false;
  @observable
  bool useSaunceNaoWebview = false;
  @observable
  String? format = "";
  @observable
  bool feedAIBadge = false;
  @observable
  String? ignoreUpdateVersion;
  @observable
  bool autoTagWhenStar = false;
  @observable
  bool hapticFeedback = true;
  static const String intialFormat = "{illust_id}_p{part}";

  @action
  setHapticFeedback(bool value) async {
    await prefs.setBool(HAPTIC_FEEDBACK_KEY, value);
    hapticFeedback = value;
  }

  @action
  setFeedAIBadge(bool value) async {
    await prefs.setBool(FEED_AI_BADGE_KEY, value);
    feedAIBadge = value;
  }

  @action
  setIgnoreUpdateVersion(String? value) async {
    if (value == null || value.isEmpty) {
      await prefs.remove(IGNORE_UPDATE_VERSION_KEY);
    } else {
      await prefs.setString(IGNORE_UPDATE_VERSION_KEY, value);
    }
    ignoreUpdateVersion = value;
  }

  @action
  setCrossAdapt(bool value) async {
    crossAdapt = value;
    await prefs.setBool(CROSS_ADAPT_KEY, value);
  }

  @action
  setCrossAdapterWidth(int value) async {
    crossAdapterWidth = value;
  }

  persisitCrossAdapterWidth(int value) async {
    await prefs.setInt(CROSS_ADAPT_WIDTH_KEY, value);
  }

  @action
  setHCrossAdapt(bool value) async {
    hCrossAdapt = value;
    await prefs.setBool(H_CROSS_ADAPT_KEY, value);
  }

  @action
  setHCrossAdapterWidth(int value) async {
    hCrossAdapterWidth = value;
  }

  persisitHCrossAdapterWidth(int value) async {
    await prefs.setInt(H_CROSS_ADAPT_WIDTH_KEY, value);
  }

  @action
  setNameEval(String value) async {
    await prefs.setString(NAME_EVAL_KEY, value);
    nameEval = value;
  }

  @action
  setIsClearnOldFormatFile(bool v) async {
    await prefs.setBool(IS_CLEAR_OLD_FORMAT_FILE_KEY, v);
    isClearOldFormatFile = v;
  }

  @action
  setOverSanityLevelFolder(bool v) async {
    await prefs.setBool(IS_OVER_SANITY_LEVEL_FOLDER, v);
    overSanityLevelFolder = v;
  }

  @action
  setIsReturnAgainToExit(bool value) async {
    await prefs.setBool(IS_RETURN_AGAIN_TO_EXIT_KEY, value);
    this.isReturnAgainToExit = value;
  }

  @action
  setStorePath(String path) async {
    await prefs.setString(STORE_PATH_KEY, path);
    storePath = path;
  }

  @action
  setFollowAfterStar(bool value) async {
    await prefs.setBool(IS_FOLLOW_AFTER_STAR, value);
    followAfterStar = value;
  }

  @action
  setFileNameEval(int value) async {
    await prefs.setInt("file_name_eval", value);
    fileNameEval = value;
  }

  @observable
  Color seedColor = Colors.blue[400]!;

  @observable
  bool useDynamicColor = true;

  @observable
  ThemeMode themeMode = ThemeMode.system;

  @action
  setUseDynamicColor(bool value) async {
    await prefs.setBool(USE_DYNAMIC_COLOR_KEY, value);
    useDynamicColor = value;
  }

  @action
  setThemeMode(int themeMode) async {
    await prefs.setInt(THEME_MODE_KEY, themeMode);
    this.themeMode = ThemeMode.values[themeMode];
  }

  @action
  setIsBangs(bool v) async {
    await prefs.setBool(IS_BANGS_KEY, v);
    isBangs = v;
  }

  @action
  setIsAMOLED(bool v) async {
    await prefs.setBool(IS_AMOLED_KEY, v);
    isAMOLED = v;
  }

  @action
  setIsTopMode(bool v) async {
    await prefs.setBool(IS_TOPMODE_KEY, v);
    isTopMode = v;
  }

  @action
  setDefaultPrivateLike(bool v) async {
    await prefs.setBool(DEFAULT_PRIVATE_LIKE_KEY, v);
    defaultPrivateLike = v;
  }

  @action
  setPictureSource(String value) async {
    await prefs.setString(PICTURE_SOURCE_KEY, value);
    pictureSource = value;
  }

  @action
  setSaveMode(int value) async {
    await prefs.setInt(SAVE_MODE_KEY, value);
    saveMode = value;
  }

  @action
  setMaxRunningTask(int value) async {
    await prefs.setInt(MAX_RUNNING_TASK_KEY, value);
    maxRunningTask = value;
  }

  @action
  setNovelFontsizeWithoutSave(double v) async {
    novelFontsize = v;
    novelTextStyle = novelTextStyle.copyWith(fontSize: novelFontsize);
  }

  @action
  setNovelFontsize(double v) async {
    await prefs.setDouble(NOVEL_FONT_SIZE_KEY, v);
    novelFontsize = v;
    novelTextStyle = novelTextStyle.copyWith(fontSize: novelFontsize);
  }

  @action
  setSwipeChangeArtwork(bool v) async {
    await prefs.setBool(SWIPE_CHANGE_ARTWORK_KEY, v);
    swipeChangeArtwork = v;
  }

  @action
  setUseSaunceNaoWebview(bool v) async {
    await prefs.setBool(USE_SAUNCE_NAO_WEBVIEW, v);
    useSaunceNaoWebview = v;
  }

  @action
  setIllustDetailSaveSkipLongPress(bool v) async {
    await prefs.setBool(ILLUST_DETAIL_SAVE_SKIP_LONG_PRESS_KEY, v);
    illustDetailSaveSkipLongPress = v;
  }

  @action
  setAutoTagWhenStar(bool v) async {
    await prefs.setBool(AUTO_TAG_WHEN_STAR_KEY, v);
    autoTagWhenStar = v;
  }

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

  @action
  askInit() async {
    prefs = await Prefer.getInstance();
    await _restoreWelcomePageType();
    int themeModeIndex = prefs.getInt(THEME_MODE_KEY) ?? 0;
    for (var i in ThemeMode.values) {
      if (i.index == themeModeIndex) {
        this.themeMode = i;
        break;
      }
    }
    useDynamicColor = prefs.getBool(USE_DYNAMIC_COLOR_KEY) ?? true;
    var colors = prefs.getInt(SEED_COLOR_KEY);
    if (colors != null) {
      try {
        seedColor = Color(colors);
      } catch (e) {
        print(e);
      }
    }
    isAMOLED = prefs.getBool(IS_AMOLED_KEY) ?? false;
    isTopMode = prefs.getBool(IS_TOPMODE_KEY) ?? false;
    languageNum = prefs.getInt(LANGUAGE_NUM_KEY) ?? 0;
    await _restoreNetworkMode();
    pictureSource = networkMode.allowsImageSource
        ? (prefs.getString(PICTURE_SOURCE_KEY) ?? ImageHost)
        : ImageHost;
    ApiClient.Accept_Language = languageList[languageNum];
    await _applyNetworkClients();
    apiClient.httpClient.options.headers[HttpHeaders.acceptLanguageHeader] =
        ApiClient.Accept_Language;
    locale = iSupportedLocales[languageNum];
    if (Platform.isWindows || Platform.isMacOS || Platform.isLinux) {
      TrayManagerHelper.instance.updateMenuLabels();
    }
    crossAdapt = prefs.getBool(CROSS_ADAPT_KEY) ?? false;
    hCrossAdapt = prefs.getBool(H_CROSS_ADAPT_KEY) ?? false;
    final crossAdapterV = prefs.getInt(CROSS_ADAPT_WIDTH_KEY) ?? 100;
    final hCrossAdapterV = prefs.getInt(H_CROSS_ADAPT_WIDTH_KEY) ?? 100;
    crossAdapterWidth = min(2160, max(50, crossAdapterV));
    hCrossAdapterWidth = min(2160, max(50, hCrossAdapterV));
    crossCount = prefs.getInt(CROSS_COUNT_KEY) ?? 2;
    hCrossCount = prefs.getInt(H_CROSS_COUNT_KEY) ?? 4;
    feedAIBadge = prefs.getBool(FEED_AI_BADGE_KEY) ?? true;
    padMode = prefs.getInt(PAD_MODE_KEY) ?? 0;
    await Hoster.initMap();
    themeInitState = 1;
    fetcher.start(pictureSource!);
  }

  Future<void> _applyNetworkClients({
    bool echOnly = false,
    bool force = false,
  }) async {
    if (!echOnly) await PixivImage.generatePixivCache();
    if (force || !echOnly || oauthNetworkMode == NetworkMode.ech) {
      await oAuthClient.createDioClient();
    }
    if (force || !echOnly || networkMode == NetworkMode.ech) {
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
    networkMode = _restoreMode(API_NETWORK_MODE_KEY, migratedMode);
    oauthNetworkMode = _restoreMode(OAUTH_NETWORK_MODE_KEY, migratedMode);
    final lookupUrl = prefs.getString(ECH_LOOKUP_URL_KEY);
    echLookupUrl =
        lookupUrl != null && PixezNetworkSettings.isValidEchLookupUrl(lookupUrl)
        ? lookupUrl
        : null;
    final proxy = prefs.getString(PROXY_URL_KEY)?.trim();
    proxyUrl = proxy != null && PixezNetworkSettings.isValidProxyUrl(proxy)
        ? proxy
        : null;
    await prefs.setString(API_NETWORK_MODE_KEY, networkMode.code);
    await prefs.setString(OAUTH_NETWORK_MODE_KEY, oauthNetworkMode.code);
    await prefs.remove(NETWORK_MODE_KEY);
    await prefs.remove(LEGACY_DISABLE_BYPASS_SNI_KEY);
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
      welcomePageType = WelcomePageType.fromCode(storedType);
      return;
    }

    final legacyValue = prefs.getInt(LEGACY_WELCOME_PAGE_NUM_KEY);
    welcomePageType = welcomePageTypeFromLegacyIndex(
      legacyValue,
      legacyLayout: _legacyWelcomePageLayout(),
    );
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

  @action
  Future<void> init() async {
    prefs = await Prefer.getInstance();
    zoomQuality = prefs.getInt(ZOOM_QUALITY_KEY) ?? 0;
    feedPreviewQuality = prefs.getInt(FEED_PREVIEW_QUALITY) ?? 0;
    singleFolder = prefs.getBool(SINGLE_FOLDER_KEY) ?? false;
    displayMode = prefs.getInt('display_mode');
    hIsNotAllow = prefs.getBool('h_is_not_allow') ?? false;
    pictureQuality = prefs.getInt(PICTURE_QUALITY_KEY) ?? 0;
    mangaQuality = prefs.getInt(MANGA_QUALITY_KEY) ?? 0;
    isBangs = prefs.getBool(IS_BANGS_KEY) ?? false;
    isHelplessWay = prefs.getBool(ISHELPLESSWAY_KEY);
    maxRunningTask = prefs.getInt(MAX_RUNNING_TASK_KEY) ?? 2;
    isReturnAgainToExit = prefs.getBool(IS_RETURN_AGAIN_TO_EXIT_KEY) ?? false;
    isClearOldFormatFile = prefs.getBool(IS_CLEAR_OLD_FORMAT_FILE_KEY) ?? false;
    overSanityLevelFolder = prefs.getBool(IS_OVER_SANITY_LEVEL_FOLDER) ?? false;
    followAfterStar = prefs.getBool(IS_FOLLOW_AFTER_STAR) ?? false;
    nsfwMask = prefs.getBool(NSFW_MASK_KEY) ?? false;
    saveAfterStar = prefs.getBool(SAVE_AFTER_STAR) ?? false;
    starAfterSave = prefs.getBool(STAR_AFTER_SAVE) ?? false;
    novelFontsize = prefs.getDouble(NOVEL_FONT_SIZE_KEY) ?? 16.0;
    novelTextStyle = novelTextStyle.copyWith(fontSize: novelFontsize);
    saveMode =
        prefs.getInt(SAVE_MODE_KEY) ??
        (isHelplessWay == null ? 0 : (isHelplessWay! ? 2 : 1));

    splashStore.setHost(pictureSource!);
    saveEffect = prefs.getInt(SAVE_EFFECT_KEY) ?? 0;
    saveEffectEnable = prefs.getBool(SAVE_EFFECT_ENABLE_KEY) ?? false;
    copyInfoText = prefs.getString(COPY_INFO_TEXT_KEY) ?? copyInfoText;
    fileNameEval = prefs.getInt("file_name_eval") ?? 0;
    nameEval = prefs.getString(NAME_EVAL_KEY);
    defaultPrivateLike = prefs.getBool(DEFAULT_PRIVATE_LIKE_KEY) ?? false;
    longPressSaveConfirm = prefs.getBool(LONG_PRESS_SAVE_CONFIRM_KEY) ?? false;
    imagePickerType = prefs.getInt(IMAGE_PICKER_TYPE_KEY) ?? 0;
    swipeChangeArtwork = prefs.getBool(SWIPE_CHANGE_ARTWORK_KEY) ?? true;
    useSaunceNaoWebview = prefs.getBool(USE_SAUNCE_NAO_WEBVIEW) ?? false;
    dragStartX = prefs.getDouble(DRAG_START_X_KEY) ?? 0;
    autoTagWhenStar = prefs.getBool(AUTO_TAG_WHEN_STAR_KEY) ?? false;
    hapticFeedback = prefs.getBool(HAPTIC_FEEDBACK_KEY) ?? true;
    ignoreUpdateVersion = prefs.getString(IGNORE_UPDATE_VERSION_KEY);
    illustDetailSaveSkipLongPress =
        prefs.getBool(ILLUST_DETAIL_SAVE_SKIP_LONG_PRESS_KEY) ?? false;
    minimizeOnExit = prefs.getBool(MINIMIZE_ON_EXIT_KEY) ?? true;
    if (Platform.isAndroid) {
      try {
        await SecurePlugin.configSecureWindow(nsfwMask);
        var modeList = await FlutterDisplayMode.supported;
        if (displayMode != null && modeList.length > displayMode!) {
          await FlutterDisplayMode.setPreferredMode(modeList[displayMode!]);
        }
      } catch (e) {}
    }
    format = prefs.getString(SAVE_FORMAT_KEY);
    if (format == null || format!.isEmpty) format = intialFormat;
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

  @action
  setDragStartX(double value) async {
    dragStartX = value;
    prefs.setDouble(DRAG_START_X_KEY, value);
  }

  @action
  setImagePickerType(int value) async {
    await prefs.setInt(IMAGE_PICKER_TYPE_KEY, value);
    imagePickerType = value;
  }

  bool imagePickerHasChoose() {
    return prefs.getInt(IMAGE_PICKER_TYPE_KEY) != null;
  }

  @action
  setThemeData(Color data) async {
    await prefs.setInt(SEED_COLOR_KEY, data.toInt());
    seedColor = data;
  }

  @action
  setMangaQuality(int value) async {
    await prefs.setInt(MANGA_QUALITY_KEY, value);
    mangaQuality = value;
  }

  @action
  setPictureQuality(int value) async {
    await prefs.setInt(PICTURE_QUALITY_KEY, value);
    pictureQuality = value;
  }

  @action
  setCrossCount(int value) async {
    crossCount = value;
    await prefs.setInt(CROSS_COUNT_KEY, value);
  }

  @action
  setHCrossCount(int value) async {
    hCrossCount = value;
    await prefs.setInt(H_CROSS_COUNT_KEY, value);
  }

  @action
  Future<void> setWelcomePageType(WelcomePageType value) async {
    await prefs.setString(WELCOME_PAGE_TYPE_KEY, value.code);
    await prefs.remove(LEGACY_WELCOME_PAGE_NUM_KEY);
    welcomePageType = value;
  }

  @action
  Future<void> setMaterialWelcomePageIndex(int value) async {
    await setWelcomePageType(WelcomePagePlatform.material.typeAt(value));
  }

  @action
  Future<void> setFluentWelcomePageType(WelcomePageType value) async {
    await setWelcomePageType(value.normalizeFor(WelcomePagePlatform.fluent));
  }

  @action
  setHIsNotAllow(bool value) async {
    await prefs.setBool('h_is_not_allow', value);
    hIsNotAllow = value;
  }

  @action
  Future<void> setNetworkMode(NetworkMode value) async {
    await _updateNetworkSettings(() async {
      await prefs.setString(API_NETWORK_MODE_KEY, value.code);
      networkMode = value;
      if (!value.allowsImageSource) {
        pictureSource = ImageHost;
        splashStore.setHost(ImageHost);
      } else {
        pictureSource = prefs.getString(PICTURE_SOURCE_KEY) ?? ImageHost;
        splashStore.setHost(pictureSource!);
      }
      await _applyNetworkClients();
      fetcher.reloadNetwork();
    });
  }

  @action
  Future<void> setOAuthNetworkMode(NetworkMode value) async {
    await _updateNetworkSettings(() async {
      await prefs.setString(OAUTH_NETWORK_MODE_KEY, value.code);
      oauthNetworkMode = value;
      await _applyNetworkClients();
    });
  }

  @action
  Future<void> setEchLookupUrl(String value) async {
    await _updateNetworkSettings(() async {
      final input = value.trim();
      final url =
          input.isEmpty || input == PixezNetworkSettings.defaultEchLookupUrl
          ? null
          : input;
      if (url == echLookupUrl) return;
      if (url != null && !PixezNetworkSettings.isValidEchLookupUrl(url)) {
        throw ArgumentError.value(value, 'value', 'Invalid ECH lookup URL');
      }
      final saved = url == null
          ? await prefs.remove(ECH_LOOKUP_URL_KEY)
          : await prefs.setString(ECH_LOOKUP_URL_KEY, url);
      if (!saved) {
        throw StateError('Could not save the ECH lookup URL');
      }
      echLookupUrl = url;
      await _applyNetworkClients(echOnly: true);
    });
  }

  @action
  Future<void> setProxyUrl(String value) async {
    await _updateNetworkSettings(() async {
      final input = value.trim();
      final url = input.isEmpty ? null : input;
      if (url == proxyUrl) return;
      if (url != null && !PixezNetworkSettings.isValidProxyUrl(url)) {
        throw ArgumentError.value(value, 'value', 'Invalid proxy URL');
      }
      final saved = url == null
          ? await prefs.remove(PROXY_URL_KEY)
          : await prefs.setString(PROXY_URL_KEY, url);
      if (!saved) {
        throw StateError('Could not save the proxy URL');
      }
      proxyUrl = url;
      await _applyNetworkClients(force: true);
      fetcher.reloadNetwork();
    });
  }

  @action
  setDisplayMode(int value) async {
    await prefs.setInt('display_mode', value);
    displayMode = value;
  }

  @action
  Future<void> setSingleFolder(bool value) async {
    await prefs.setBool(SINGLE_FOLDER_KEY, value);
    singleFolder = value;
  }

  final languageList = Languages.map((e) => e.language).toList();

  List<Locale> iSupportedLocales = Languages.map((e) => e.locale).toList();

  @action
  setLanguageNum(int value) async {
    await prefs.setInt(LANGUAGE_NUM_KEY, value);
    languageNum = value;
    ApiClient.Accept_Language = languageList[languageNum];
    apiClient.httpClient.options.headers[HttpHeaders.acceptLanguageHeader] =
        ApiClient.Accept_Language;
    locale = iSupportedLocales[languageNum];
    if (Platform.isWindows || Platform.isMacOS || Platform.isLinux) {
      TrayManagerHelper.instance.updateMenuLabels();
    }
  }

  @action
  setFormat(String format) async {
    await prefs.setString(SAVE_FORMAT_KEY, format.trim());
    this.format = format;
  }

  @action
  Future<void> change(int value) async {
    await prefs.setInt(ZOOM_QUALITY_KEY, value);
    zoomQuality = value;
  }

  @action
  Future<void> changeFeedPreviewQuality(int value) async {
    await prefs.setInt(FEED_PREVIEW_QUALITY, value);
    feedPreviewQuality = value;
  }

  @action
  Future<void> changeNsfwMask(bool value) async {
    await prefs.setBool(NSFW_MASK_KEY, value);
    nsfwMask = value;
    await SecurePlugin.configSecureWindow(value);
  }

  @action
  Future<void> setSaveAfterStar(bool value) async {
    await prefs.setBool(SAVE_AFTER_STAR, value);
    saveAfterStar = value;
  }

  @action
  Future<void> setStarAfterSave(bool value) async {
    await prefs.setBool(STAR_AFTER_SAVE, value);
    starAfterSave = value;
  }

  @action
  Future<void> setSaveEffectEnable(bool value) async {
    await prefs.setBool(SAVE_EFFECT_ENABLE_KEY, value);
    saveEffectEnable = value;
  }

  @action
  Future<void> setSaveEffect(int value) async {
    await prefs.setInt(SAVE_EFFECT_KEY, value);
    saveEffect = value;
  }

  @action
  Future<void> setPadMode(int value) async {
    await prefs.setInt(PAD_MODE_KEY, value);
    padMode = value;
  }

  @action
  Future<void> setAnimContainer(bool anim) async {
    animContainer = anim;
  }

  @action
  Future<void> setCopyInfoText(String text) async {
    copyInfoText = text;
    await prefs.setString(COPY_INFO_TEXT_KEY, text);
  }

  @action
  Future<void> setLongPressSaveConfirm(bool value) async {
    await prefs.setBool(LONG_PRESS_SAVE_CONFIRM_KEY, value);
    longPressSaveConfirm = value;
  }

  @action
  Future<void> setMinimizeOnExit(bool value) async {
    minimizeOnExit = value;
    await prefs.setBool(MINIMIZE_ON_EXIT_KEY, value);
  }

  String illustToShareInfoText(Illusts illusts) {
    final str = copyInfoText
        .replaceAll('{illust_id}', illusts.id.toString())
        .replaceAll("{user_name}", illusts.user.name)
        .replaceAll("{tags}", illusts.tags.map((e) => e.name).join(', '))
        .replaceAll("{user_id}", illusts.user.id.toString())
        .replaceAll("{title}", illusts.title);
    return str;
  }
}
