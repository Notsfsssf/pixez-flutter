import 'dart:async';
import 'dart:io';

import 'package:bot_toast/bot_toast.dart';
import 'package:dynamic_color/dynamic_color.dart';
import 'package:fluent_ui/fluent_ui.dart';
import 'package:material_ui/material_ui.dart'
    as material_ui
    show ColorScheme, GlobalMaterialLocalizations, ThemeMode;
import 'package:flutter/services.dart';
import 'package:pixez/constants.dart';
import 'package:pixez/fluent/page/splash/splash_page.dart';
import 'package:pixez/main.dart';
import 'package:pixez/store/user_setting.dart';
import 'package:pixez/src/generated/i18n/app_localizations.dart';
import 'package:nativeapi/nativeapi.dart'
    as nativeapi
    show Application, Brightness;
import 'package:window_manager/window_manager.dart';

final _effectController = _WindowEffectController();

initFluent(List<String> args) async {
  if (!Constants.isFluent) return;

  final window = WindowManager.instance.getCurrent();
  if (window == null) return;

  window.titleBarStyle = TitleBarStyle.hidden;
  window.center();
  window.minimumSize = const Size(350, 600).toNative();

  // Linux/macOS 的 runner 会在 Flutter 首帧时显示窗口，这里提前
  // show/focus 会先露出一个空窗口。
  if (!Platform.isWindows) {
    _effectController.effect.value = VisualEffect.none;
    return;
  }

  _effectController.effect.value = await getEffect();
  window.show();
  window.focus();
}

Future<VisualEffect> getEffect() async {
  if (Window.isVisualEffectSupported(VisualEffect.micaAlt))
    return VisualEffect.micaAlt;
  if (Window.isVisualEffectSupported(VisualEffect.mica))
    return VisualEffect.mica;
  if (Window.isVisualEffectSupported(VisualEffect.acrylic))
    return VisualEffect.acrylic;
  if (Window.isVisualEffectSupported(VisualEffect.blur))
    return VisualEffect.blur;

  return VisualEffect.none;
}

Widget buildFluentUI(BuildContext context, UserSettingState userSetting) {
  if (!Constants.isFluent) return Container();

  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      systemNavigationBarColor: Colors.transparent,
      systemNavigationBarDividerColor: Colors.transparent,
      systemNavigationBarContrastEnforced: false,
      statusBarColor: Colors.transparent,
    ),
  );
  final botToastBuilder = BotToastInit();

  return ValueListenableBuilder<VisualEffect>(
    valueListenable: _effectController.effect,
    builder: (context, effect, child) => DynamicColorBuilder(
      builder: (lightDynamic, darkDynamic) {
        {
          material_ui.ColorScheme lightColorScheme;
          material_ui.ColorScheme darkColorScheme;
          if (userSetting.useDynamicColor &&
              lightDynamic != null &&
              darkDynamic != null) {
            lightColorScheme = lightDynamic.harmonized();
            darkColorScheme = darkDynamic.harmonized();
          } else {
            Color primary = userSetting.seedColor;
            lightColorScheme = material_ui.ColorScheme.fromSeed(
              seedColor: primary,
            );
            darkColorScheme = material_ui.ColorScheme.fromSeed(
              seedColor: primary,
              brightness: Brightness.dark,
            );
          }

          final isDark = switch (userSetting.themeMode) {
            material_ui.ThemeMode.dark => true,
            material_ui.ThemeMode.system =>
              MediaQuery.platformBrightnessOf(context) == Brightness.dark,
            material_ui.ThemeMode.light => false,
          };

          if (Platform.isWindows) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              _effectController.scheduleUpdate(effect, dark: isDark);
            });
          }
          final focusTheme = FocusThemeData(
            glowFactor: is10footScreen(context) ? 2.0 : 0.0,
          );

          if (userSetting.themeInitState != 1) {
            return FluentTheme(
              data: isDark ? FluentThemeData.dark() : FluentThemeData.light(),
              child: Container(child: Center(child: ProgressRing())),
            );
          }

          return FluentApp(
            navigatorObservers: [BotToastNavigatorObserver(), routeObserver],
            locale: userSetting.locale,
            home: Builder(
              builder: (context) {
                return AnnotatedRegion<SystemUiOverlayStyle>(
                  value: SystemUiOverlayStyle(
                    systemNavigationBarColor: Colors.transparent,
                    systemNavigationBarDividerColor: Colors.transparent,
                    systemNavigationBarContrastEnforced: false,
                    statusBarColor: Colors.transparent,
                  ),
                  child: SplashPage(),
                );
              },
            ),
            title: 'PixEz',
            builder: (context, child) {
              child = botToastBuilder(context, child);
              return Directionality(
                textDirection: TextDirection.ltr,
                child: child,
              );
            },
            themeMode: ThemeMode.values[userSetting.themeMode.index],
            theme: FluentThemeData.light().copyWith(
              visualDensity: VisualDensity.standard,
              accentColor: lightColorScheme.primary.toAccentColor(),
              scaffoldBackgroundColor: userSetting.isAMOLED
                  ? Colors.white
                  : null,
              micaBackgroundColor: Colors.transparent,
              cardColor: lightColorScheme.surfaceContainer,
              focusTheme: focusTheme,
              navigationPaneTheme: effect != VisualEffect.none
                  ? NavigationPaneThemeData(
                      highlightColor: lightColorScheme.primary,
                      backgroundColor: Colors.transparent,
                    )
                  : null,
            ),
            darkTheme: FluentThemeData.dark().copyWith(
              visualDensity: VisualDensity.standard,
              accentColor: darkColorScheme.primary.toAccentColor(),
              scaffoldBackgroundColor: userSetting.isAMOLED
                  ? Colors.black
                  : null,
              micaBackgroundColor: Colors.transparent,
              cardColor: darkColorScheme.surfaceContainer,
              focusTheme: focusTheme,
              navigationPaneTheme: effect != VisualEffect.none
                  ? NavigationPaneThemeData(
                      highlightColor: darkColorScheme.primary,
                      backgroundColor: Colors.transparent,
                    )
                  : null,
            ),
            localizationsDelegates: [
              _FluentLocalizationsDelegate(),
              AppLocalizations.delegate,
              ...material_ui.GlobalMaterialLocalizations.delegates,
            ],
            supportedLocales: AppLocalizations.supportedLocales,
          );
        }
      },
    ),
  );
}

class _FluentLocalizationsDelegate
    extends LocalizationsDelegate<FluentLocalizations> {
  const _FluentLocalizationsDelegate();

  @override
  bool isSupported(Locale locale) {
    return AppLocalizations.supportedLocales.contains(locale);
  }

  @override
  Future<FluentLocalizations> load(Locale locale) {
    return FluentLocalizations.delegate.load(locale);
  }

  @override
  bool shouldReload(covariant LocalizationsDelegate<FluentLocalizations> old) {
    return false;
  }
}

class _WindowEffectController {
  /// 当前的窗口背景特效。系统不支持或应用失败时会回退到
  /// [VisualEffect.none]，让主题重新按不透明背景绘制。
  final ValueNotifier<VisualEffect> effect = ValueNotifier(VisualEffect.none);

  ({VisualEffect effect, bool dark})? _lastRequested;
  ({VisualEffect effect, bool dark})? _pending;
  Future<void>? _updateFuture;

  void scheduleUpdate(VisualEffect nextEffect, {required bool dark}) {
    if (!Platform.isWindows) return;

    final next = (effect: nextEffect, dark: dark);
    if (_pending == next || (_pending == null && _lastRequested == next)) {
      return;
    }

    _pending = next;
    _updateFuture ??= _drainUpdates();
  }

  Future<void> _drainUpdates() async {
    try {
      while (_pending != null) {
        final target = _pending!;
        _pending = null;
        _lastRequested = target;
        debugPrint("背景特效: ${target.effect}; 暗色主题: ${target.dark};");
        await _apply(target.effect, dark: target.dark);
      }
    } finally {
      _updateFuture = null;
      if (_pending != null) {
        _updateFuture = _drainUpdates();
      }
    }
  }

  /// 应用窗口背景特效。失败时回退到不透明主题，避免透明面板画在
  /// 没有背景特效的窗口上。
  Future<void> _apply(VisualEffect targetEffect, {required bool dark}) async {
    try {
      nativeapi.Application.instance.setBrightness(
        dark ? nativeapi.Brightness.dark : nativeapi.Brightness.light,
      );
      final applied =
          WindowManager.instance.getCurrent()?.setVisualEffect(targetEffect) ??
          false;
      if (!applied && targetEffect != VisualEffect.none) {
        debugPrint("应用背景特效失败，回退到不透明主题");
        effect.value = VisualEffect.none;
      }
    } catch (error) {
      debugPrint("应用背景特效失败，回退到不透明主题: $error");
      effect.value = VisualEffect.none;
    }
  }
}
