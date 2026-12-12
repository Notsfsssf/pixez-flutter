import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:pixez/component/pixiv_image.dart' show ImageCatHost, ImageHost;
import 'package:pixez/i18n.dart';
import 'package:pixez/network/network_mode.dart';
import 'package:pixez/network/pixez_network_settings.dart';
import 'package:pixez/src/generated/i18n/app_localizations.dart';
import 'package:pixez/store/user_setting.dart';

enum NetworkService {
  api,
  oauth;

  String title(AppLocalizations labels) => switch (this) {
    api => labels.network_mode_api_service,
    oauth => labels.network_mode_oauth,
  };

  NetworkMode mode(UserSettingState settings) => switch (this) {
    api => settings.networkMode,
    oauth => settings.oauthNetworkMode,
  };
}

extension NetworkModeLabels on NetworkMode {
  String title(AppLocalizations labels) => switch (this) {
    NetworkMode.compat => labels.network_mode_compat,
    NetworkMode.ech => labels.network_mode_ech,
    NetworkMode.http3 => labels.network_mode_http3,
    NetworkMode.standard => labels.network_mode_standard,
  };

  String description(AppLocalizations labels) => switch (this) {
    NetworkMode.compat => labels.network_mode_compat_message,
    NetworkMode.ech => labels.network_mode_ech_message,
    NetworkMode.http3 => labels.network_mode_http3_message,
    NetworkMode.standard => labels.network_mode_standard_message,
  };
}

enum NetworkAddress {
  proxy,
  ech,
  echDomain;

  static List<NetworkAddress> forSettings(UserSettingState settings) => [
    proxy,
    if (settings.networkMode == NetworkMode.ech ||
        settings.oauthNetworkMode == NetworkMode.ech) ...[
      ech,
      echDomain,
    ],
  ];

  String title(AppLocalizations labels) => switch (this) {
    proxy => labels.proxy_address,
    ech => labels.ech_lookup_url,
    echDomain => labels.ech_lookup_domain,
  };

  String description(AppLocalizations labels) => switch (this) {
    proxy => labels.proxy_address_description,
    ech => labels.ech_lookup_url_description,
    echDomain => labels.ech_lookup_domain_description,
  };

  String get hint => switch (this) {
    proxy => 'http://127.0.0.1:7890',
    ech => PixezNetworkSettings.defaultEchLookupUrl,
    echDomain => PixezNetworkSettings.defaultEchLookupDomain,
  };

  String? value(UserSettingState settings) => switch (this) {
    proxy => settings.proxyUrl,
    ech => settings.echLookupUrl,
    echDomain => settings.echLookupDomain,
  };

  String summary(AppLocalizations labels, UserSettingState settings) {
    final url = value(settings);
    if (url != null) return networkAddressSummary(url);
    return this == proxy ? labels.proxy_address_system : hint;
  }

  String? validate(AppLocalizations labels, String? input) {
    final url = input?.trim() ?? '';
    if (url.isEmpty) return null;
    return switch (this) {
      proxy when !PixezNetworkSettings.isValidProxyUrl(url) =>
        labels.proxy_address_invalid,
      ech when !PixezNetworkSettings.isValidEchLookupUrl(url) =>
        labels.ech_lookup_url_invalid,
      echDomain when !PixezNetworkSettings.isValidEchLookupDomain(url) =>
        labels.ech_lookup_domain_invalid,
      _ => null,
    };
  }
}

/// Omit credentials from the overview, including in scheme-relative image URLs.
String networkAddressSummary(String address) => address.replaceFirstMapped(
  RegExp(r'^((?:[a-zA-Z][a-zA-Z\d+.\-]*:)?//)?[^/?#]*@'),
  (match) => match[1] ?? '',
);

enum ImageSourceChoice {
  official,
  mirror,
  custom;

  String? get host => switch (this) {
    official => ImageHost,
    mirror => ImageCatHost,
    custom => null,
  };

  static ImageSourceChoice fromSource(String source) => switch (source) {
    ImageHost => official,
    ImageCatHost => mirror,
    _ => custom,
  };

  String title(AppLocalizations labels) => switch (this) {
    official => labels.image_source_official,
    mirror => labels.image_source_mirror,
    custom => labels.custom_host,
  };
}

/// Both settings pages use the same commit and cancellation behavior.
mixin NetworkSettingsActions<T extends ConsumerStatefulWidget>
    on ConsumerState<T> {
  bool applying = false;

  Future<NetworkMode?> pickMode(NetworkService service, NetworkMode current);
  Future<String?> pickAddress(NetworkAddress address, String? current);
  Future<String?> pickImageSource(String current);
  void showSaveError(String title);

  Future<void> selectMode(NetworkService service) async {
    final current = service.mode(ref.read(userSettingProvider));
    final mode = await pickMode(service, current);
    if (!mounted || mode == null || mode == current) return;
    final settings = ref.read(userSettingProvider.notifier);
    await _apply(
      service.title(I18n.of(context)),
      () => switch (service) {
        NetworkService.api => settings.setNetworkMode(mode),
        NetworkService.oauth => settings.setOAuthNetworkMode(mode),
      },
    );
  }

  Future<void> editAddress(NetworkAddress address) async {
    final current = address.value(ref.read(userSettingProvider));
    final result = await pickAddress(address, current);
    if (!mounted || result == null || result == (current ?? '')) return;
    final settings = ref.read(userSettingProvider.notifier);
    await _apply(
      address.title(I18n.of(context)),
      () => switch (address) {
        NetworkAddress.proxy => settings.setProxyUrl(result),
        NetworkAddress.ech => settings.setEchLookupUrl(result),
        NetworkAddress.echDomain => settings.setEchLookupDomain(result),
      },
    );
  }

  Future<void> editImageSource() async {
    final current = ref.read(userSettingProvider).pictureSource;
    final source = await pickImageSource(current);
    if (!mounted || source == null || source == current) return;
    await _apply(
      I18n.of(context).image_site,
      () => ref.read(userSettingProvider.notifier).setPictureSource(source),
    );
  }

  Future<void> _apply(String title, Future<void> Function() update) async {
    setState(() => applying = true);
    try {
      await update();
    } catch (_) {
      if (mounted) showSaveError(title);
    } finally {
      if (mounted) setState(() => applying = false);
    }
  }
}
