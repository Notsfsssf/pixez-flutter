import 'package:fluent_ui/fluent_ui.dart' as fluent;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart' as material;
import 'package:pixez/component/pixiv_image.dart' show ImageCatHost, ImageHost;
import 'package:pixez/fluent/page/network/network_page.dart' as desktop;
import 'package:pixez/network/network_mode.dart';
import 'package:pixez/page/network/network_page.dart' as mobile;
import 'package:pixez/src/generated/i18n/app_localizations.dart';
import 'package:pixez/store/user_setting.dart';

class _MemorySettings extends UserSetting {
  _MemorySettings(this.initial);

  final UserSettingState initial;
  UserSettingState get current => state;

  @override
  UserSettingState build() => initial;

  @override
  Future<void> setNetworkMode(NetworkMode value) async {
    state = state.copyWith(networkMode: value);
  }

  @override
  Future<void> setOAuthNetworkMode(NetworkMode value) async {
    state = state.copyWith(oauthNetworkMode: value);
  }

  @override
  Future<void> setPictureSource(String value) async {
    state = state.copyWith(pictureSource: value);
  }

  @override
  Future<void> setProxyUrl(String value) async {
    state = state.copyWith(proxyUrl: value.isEmpty ? null : value);
  }

  @override
  Future<void> setEchLookupDomain(String value) async {
    state = state.copyWith(echLookupDomain: value.isEmpty ? null : value);
  }

  @override
  Future<void> setEchLookupUrl(String value) async {
    state = state.copyWith(echLookupUrl: value.isEmpty ? null : value);
  }
}

Future<_MemorySettings> _openPage(
  WidgetTester tester, {
  required bool useFluent,
  UserSettingState initial = const UserSettingState(),
}) async {
  final settings = _MemorySettings(initial);
  const locale = Locale('en', 'US');
  await tester.binding.setSurfaceSize(const Size(350, 650));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    ProviderScope(
      overrides: [userSettingProvider.overrideWith(() => settings)],
      child: useFluent
          ? const fluent.FluentApp(
              locale: locale,
              localizationsDelegates: [
                fluent.FluentLocalizations.delegate,
                ...AppLocalizations.localizationsDelegates,
              ],
              supportedLocales: AppLocalizations.supportedLocales,
              home: desktop.NetworkPage(),
            )
          : const material.MaterialApp(
              locale: locale,
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              home: mobile.NetworkPage(),
            ),
    ),
  );
  await tester.pumpAndSettle();
  return settings;
}

Future<void> _tapLabel(WidgetTester tester, String label) async {
  // A picker and the page beneath it can both display the selected value.
  final target = find.text(label).last;
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  await tester.tap(target);
  await tester.pumpAndSettle();
}

void main() {
  final labels = lookupAppLocalizations(const Locale('en', 'US'));

  for (final useFluent in [false, true]) {
    group(useFluent ? 'Fluent' : 'Material', () {
      testWidgets('each service controls its own connection mode', (
        tester,
      ) async {
        final settings = await _openPage(tester, useFluent: useFluent);

        expect(find.text(labels.network_tip), findsOneWidget);
        expect(find.text(labels.proxy_address).hitTestable(), findsOneWidget);
        await _tapLabel(tester, labels.network_advanced);
        expect(find.text(labels.proxy_address).hitTestable(), findsNothing);
        await _tapLabel(tester, labels.network_advanced);
        expect(find.text(labels.ech_lookup_url), findsOneWidget);

        await _tapLabel(tester, labels.network_mode_api_service);
        await _tapLabel(tester, labels.network_mode_standard);
        expect(settings.current.networkMode, NetworkMode.standard);
        expect(settings.current.oauthNetworkMode, NetworkMode.ech);
        expect(find.text(labels.network_mode_standard), findsOneWidget);
        expect(find.text(labels.network_mode_ech), findsOneWidget);
        expect(find.text(labels.image_site), findsNothing);
        expect(find.text(labels.ech_lookup_url), findsOneWidget);

        await _tapLabel(tester, labels.network_mode_oauth);
        await _tapLabel(tester, labels.network_mode_compat);
        expect(settings.current.networkMode, NetworkMode.standard);
        expect(settings.current.oauthNetworkMode, NetworkMode.compat);
        expect(find.text(labels.ech_lookup_url), findsNothing);
        expect(find.text(labels.ech_lookup_domain), findsNothing);

        await _tapLabel(tester, labels.network_mode_api_service);
        await _tapLabel(tester, labels.network_mode_ech);
        expect(find.text(labels.image_site), findsOneWidget);
        expect(find.text(labels.ech_lookup_url), findsOneWidget);
      });

      testWidgets('image source changes apply only on save', (tester) async {
        const source = 'https://images.example.org:8443/art';
        final input = find.byType(EditableText);
        final settings = await _openPage(tester, useFluent: useFluent);

        await _tapLabel(tester, labels.image_site);
        await _tapLabel(tester, labels.custom_host);
        await tester.enterText(input, 'invalid host');
        await _tapLabel(tester, labels.save);
        expect(find.text(labels.image_source_invalid), findsOneWidget);
        expect(settings.current.pictureSource, ImageHost);
        await tester.enterText(input, source);
        await _tapLabel(tester, labels.cancel);
        expect(settings.current.pictureSource, ImageHost);

        await _tapLabel(tester, labels.image_site);
        await _tapLabel(tester, labels.custom_host);
        await tester.enterText(input, source);
        await _tapLabel(tester, labels.save);
        expect(settings.current.pictureSource, source);

        await _tapLabel(tester, labels.image_site);
        expect(tester.widget<EditableText>(input).controller.text, source);
        await _tapLabel(tester, labels.image_source_mirror);
        expect(input, findsNothing);
        await _tapLabel(tester, labels.save);
        expect(settings.current.pictureSource, ImageCatHost);

        await _tapLabel(tester, labels.image_site);
        await _tapLabel(tester, labels.image_source_official);
        await _tapLabel(tester, labels.save);
        expect(settings.current.pictureSource, ImageHost);
      });

      testWidgets('address editors validate and save independently', (
        tester,
      ) async {
        const proxy = 'socks5://reader:password@127.0.0.1:1080';
        const echLookup = 'https://dns.example.org/dns-query';
        final settings = await _openPage(
          tester,
          useFluent: useFluent,
          initial: const UserSettingState(proxyUrl: proxy),
        );
        expect(find.textContaining('127.0.0.1'), findsOneWidget);
        expect(find.textContaining('password'), findsNothing);

        final input = find.byType(EditableText);
        await _tapLabel(tester, labels.ech_lookup_url);
        await tester.enterText(input, echLookup);
        await _tapLabel(tester, labels.save);
        expect(settings.current.echLookupUrl, echLookup);
        expect(settings.current.proxyUrl, proxy);

        await _tapLabel(tester, labels.ech_lookup_domain);
        await tester.enterText(input, echLookup);
        await _tapLabel(tester, labels.save);
        expect(find.text(labels.ech_lookup_domain_invalid), findsOneWidget);
        await tester.enterText(input, 'ech.example.org');
        await _tapLabel(tester, labels.save);
        expect(settings.current.echLookupDomain, 'ech.example.org');
        expect(settings.current.echLookupUrl, echLookup);
        await _tapLabel(tester, labels.ech_lookup_domain);
        expect(
          tester.widget<EditableText>(input).controller.text,
          'ech.example.org',
        );
        await tester.enterText(input, '');
        await _tapLabel(tester, labels.save);
        expect(settings.current.echLookupDomain, isNull);
        expect(find.text('cloudflare-ech.com'), findsOneWidget);

        await _tapLabel(tester, labels.proxy_address);
        expect(tester.widget<EditableText>(input).controller.text, proxy);
        await tester.enterText(input, 'invalid proxy');
        await _tapLabel(tester, labels.save);
        expect(find.text(labels.proxy_address_invalid), findsOneWidget);
        expect(settings.current.proxyUrl, proxy);

        await tester.enterText(input, '');
        await _tapLabel(tester, labels.save);
        expect(settings.current.proxyUrl, isNull);
        expect(settings.current.echLookupUrl, echLookup);
        expect(find.text(labels.proxy_address_system), findsOneWidget);
      });
    });
  }
}
