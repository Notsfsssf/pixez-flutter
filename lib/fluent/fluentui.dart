import 'dart:io';

import 'package:bot_toast/bot_toast.dart';
import 'package:dynamic_color/dynamic_color.dart';
import 'package:fluent_ui/fluent_ui.dart';
import 'package:material_ui/material_ui.dart'
    as material_ui
    show ColorScheme, GlobalMaterialLocalizations, ThemeMode;
import 'package:flutter/services.dart';
import 'package:flutter_acrylic/flutter_acrylic.dart';
import 'package:pixez/constants.dart';
import 'package:pixez/fluent/page/splash/splash_page.dart';
import 'package:pixez/main.dart';
import 'package:pixez/store/user_setting.dart';
import 'package:pixez/src/generated/i18n/app_localizations.dart';
import 'package:pixez_win32/pixez_win32.dart';
import 'package:window_manager/legacy.dart';

WindowEffect? _effect = null;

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
      // The Linux runner shows the GTK window on Flutter's first frame.
      if (!Platform.isWindows) {
        _effect = WindowEffect.disabled;
        return;
      }

      await Window.initialize();
      Window.hideWindowControls();
      _effect = await _getWindowsEffect();
      await windowManager.show();
      await windowManager.focus();
    },
  );
}

Future<WindowEffect> _getWindowsEffect() async {
  if (await Win32.isBuildOrGreater(22523)) {
    return WindowEffect.tabbed;
  }
  if (await Win32.isBuildOrGreater(22000)) {
    return WindowEffect.mica;
  }
  return WindowEffect.disabled;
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

  return DynamicColorBuilder(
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

        if (Platform.isWindows && _effect != null) {
          debugPrint("背景特效: $_effect; 暗色主题: $isDark;");
          Window.setEffect(effect: _effect!, dark: isDark);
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
            scaffoldBackgroundColor: userSetting.isAMOLED ? Colors.white : null,
            micaBackgroundColor: Colors.transparent,
            cardColor: lightColorScheme.surfaceContainer,
            focusTheme: focusTheme,
            navigationPaneTheme: _effect != WindowEffect.disabled
                ? NavigationPaneThemeData(
                    highlightColor: lightColorScheme.primary,
                    backgroundColor: Colors.transparent,
                  )
                : null,
          ),
          darkTheme: FluentThemeData.dark().copyWith(
            visualDensity: VisualDensity.standard,
            accentColor: darkColorScheme.primary.toAccentColor(),
            scaffoldBackgroundColor: userSetting.isAMOLED ? Colors.black : null,
            micaBackgroundColor: Colors.transparent,
            cardColor: darkColorScheme.surfaceContainer,
            focusTheme: focusTheme,
            navigationPaneTheme: _effect != WindowEffect.disabled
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
