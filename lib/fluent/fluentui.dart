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
import 'package:window_manager/legacy.dart' hide WindowManager;
import 'package:window_manager/window_manager.dart';

/// 当前的窗口背景特效。系统不支持或应用失败时会回退到
/// [VisualEffect.none]，让主题重新按不透明背景绘制。
final ValueNotifier<VisualEffect> _effect = ValueNotifier(
  VisualEffect.none,
);

({VisualEffect effect, bool dark})? _lastRequestedEffect;
({VisualEffect effect, bool dark})? _pendingEffect;
Future<void>? _effectUpdateFuture;

void _scheduleEffectUpdate(VisualEffect effect, {required bool dark}) {
  if (!Platform.isWindows) return;

  final next = (effect: effect, dark: dark);
  if (_pendingEffect == next ||
      (_pendingEffect == null && _lastRequestedEffect == next)) {
    return;
  }

  _pendingEffect = next;
  _effectUpdateFuture ??= _drainEffectUpdates();
}

Future<void> _drainEffectUpdates() async {
  try {
    while (_pendingEffect != null) {
      final target = _pendingEffect!;
      _pendingEffect = null;
      _lastRequestedEffect = target;
      debugPrint("背景特效: ${target.effect}; 暗色主题: ${target.dark};");
      await _applyEffect(target.effect, dark: target.dark);
    }
  } finally {
    _effectUpdateFuture = null;
    if (_pendingEffect != null) {
      _effectUpdateFuture = _drainEffectUpdates();
    }
  }
}

initFluent(List<String> args) async {
  if (!Constants.isFluent) return;

  // Must add this line.
  await windowManager.ensureInitialized();
  await windowManager.waitUntilReadyToShow(
    WindowOptions(
      titleBarStyle: TitleBarStyle.hidden,
      center: true,
      skipTaskbar: false,
      minimumSize: const Size(350, 600),
    ),
    () async {
      // Linux/macOS 的 runner 会在 Flutter 首帧时显示窗口，这里提前
      // show/focus 会先露出一个空窗口。
      if (!Platform.isWindows) {
        _effect.value = VisualEffect.none;
        return;
      }

      _effect.value = await getEffect();
      await windowManager.show();
      await windowManager.focus();
    },
  );
}

/// 应用窗口背景特效。失败时回退到不透明主题，避免透明面板画在
/// 没有背景特效的窗口上。
Future<void> _applyEffect(VisualEffect effect, {required bool dark}) async {
  try {
    await windowManager.setBrightness(dark ? Brightness.dark : Brightness.light);
    final applied =
        WindowManager.instance.getCurrent()?.setVisualEffect(effect) ??
        false;
    if (!applied && effect != VisualEffect.none) {
      debugPrint("应用背景特效失败，回退到不透明主题");
      _effect.value = VisualEffect.none;
    }
  } catch (error) {
    debugPrint("应用背景特效失败，回退到不透明主题: $error");
    _effect.value = VisualEffect.none;
  }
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
    valueListenable: _effect,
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
              _scheduleEffectUpdate(effect, dark: isDark);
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
