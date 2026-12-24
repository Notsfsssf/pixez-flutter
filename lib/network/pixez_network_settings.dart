import 'dart:io';

import 'package:pixez/er/hoster.dart';
import 'package:pixez/er/pixiv_image_source.dart';
import 'package:pixez/network/network_mode.dart';
import 'package:rhttp/rhttp.dart' as r;

class PixezNetworkSettings {
  static const appApiHost = 'app-api.pixiv.net';
  static const oauthHost = 'oauth.secure.pixiv.net';
  static const accountHost = 'accounts.pixiv.net';
  static const imageHost = 'i.pximg.net';
  static const imageStaticHost = 's.pximg.net';
  static const defaultEchLookupUrl = 'https://223.5.5.5/dns-query';
  static const defaultEchLookupDomain = 'cloudflare-ech.com';

  /// Cloudflare anycast addresses. Pixiv is selected by SNI, so any reachable
  /// edge can serve the API and image hosts over HTTP/3.
  static const http3EdgeAddresses = <String>[
    '104.18.42.239',
    '172.64.145.1',
    '104.18.10.118',
    '104.18.11.118',
  ];

  static bool isValidProxyUrl(String value) {
    if (RegExp(r'\s').hasMatch(value)) return false;
    try {
      final url = Uri.parse(value);
      return const {
            'http',
            'https',
            'socks5',
            'socks5h',
          }.contains(url.scheme.toLowerCase()) &&
          url.host.isNotEmpty &&
          url.port > 0 &&
          url.port <= 65535 &&
          !url.hasQuery &&
          !url.hasFragment;
    } on FormatException {
      return false;
    }
  }

  static bool isValidEchLookupUrl(String value) {
    if (RegExp(r'\s').hasMatch(value)) return false;
    try {
      final url = Uri.parse(value);
      return url.scheme == 'https' &&
          url.host.isNotEmpty &&
          url.port > 0 &&
          url.port <= 65535 &&
          url.userInfo.isEmpty &&
          !url.hasFragment;
    } on FormatException {
      return false;
    }
  }

  static bool isValidEchLookupDomain(String value) {
    final domain = value.endsWith('.')
        ? value.substring(0, value.length - 1)
        : value;
    final label = RegExp(r'^[a-zA-Z0-9](?:[a-zA-Z0-9-]{0,61}[a-zA-Z0-9])?$');
    return domain.length <= 253 &&
        InternetAddress.tryParse(domain) == null &&
        domain.split('.').every(label.hasMatch);
  }

  static r.ClientSettings? forHost(
    String host,
    NetworkMode mode, {
    String? echLookupUrl,
    String? echLookupDomain,
    String? proxyUrl,
  }) {
    final proxySettings = proxyUrl == null
        ? null
        : r.ProxySettings.proxy(proxyUrl);
    if (mode == NetworkMode.standard) {
      return proxySettings == null
          ? null
          : r.ClientSettings(proxySettings: proxySettings);
    }
    if (mode == NetworkMode.ech) {
      return r.ClientSettings(
        enableEch: true,
        requireEch: true,
        echLookupUrl: echLookupUrl,
        echLookupDomain: echLookupDomain,
        proxySettings: proxySettings,
        tlsSettings: r.TlsSettings(
          verifyCertificates: true,
          rootCertSource: r.RootCertSource.webpki,
          sni: true,
        ),
        dnsSettings: r.DnsSettings.static(
          overrides: {
            appApiHost: ['104.18.10.118', '104.18.11.118'],
            oauthHost: ['104.18.10.118', '104.18.11.118'],
            accountHost: ['104.18.10.118', '104.18.11.118'],
          },
        ),
      );
    }
    if (mode == NetworkMode.http3) return http3();
    return compatible(proxySettings: proxySettings);
  }

  static r.ClientSettings? forImages(
    String? host,
    NetworkMode mode, {
    String? proxyUrl,
  }) {
    final proxySettings = proxyUrl == null
        ? null
        : r.ProxySettings.proxy(proxyUrl);
    if (mode == NetworkMode.http3 && isOfficialImageSource(host)) {
      return http3();
    }
    if (mode == NetworkMode.standard || host != imageHost) {
      return proxySettings == null
          ? null
          : r.ClientSettings(proxySettings: proxySettings);
    }
    return compatible(proxySettings: proxySettings);
  }

  /// Pixiv-owned image hosts are served by the Cloudflare edges over HTTP/3,
  /// so the official image host qualifies however it is written.
  static bool isOfficialImageSource(String? source) =>
      const {imageHost, imageStaticHost}.contains(
        PixivImageSource.sourceHost(source),
      );

  static r.ClientSettings http3() {
    final addresses = http3EdgeAddresses;
    return r.ClientSettings(
      httpVersionPref: r.HttpVersionPref.http3,
      proxySettings: const r.ProxySettings.noProxy(),
      // A dropped QUIC handshake would otherwise hang forever: the QUIC
      // connector has no connect timeout, so bound the whole request.
      timeoutSettings: const r.TimeoutSettings(
        connectTimeout: Duration(seconds: 15),
        timeout: Duration(minutes: 3),
      ),
      tlsSettings: const r.TlsSettings(
        verifyCertificates: true,
        rootCertSource: r.RootCertSource.webpki,
        sni: true,
      ),
      dnsSettings: r.DnsSettings.static(
        overrides: {
          appApiHost: addresses,
          oauthHost: addresses,
          accountHost: addresses,
          imageHost: addresses,
          imageStaticHost: addresses,
        },
      ),
    );
  }

  static r.ClientSettings compatible({r.ProxySettings? proxySettings}) {
    return r.ClientSettings(
      proxySettings: proxySettings,
      tlsSettings: r.TlsSettings(verifyCertificates: false, sni: false),
      dnsSettings: r.DnsSettings.dynamic(
        resolver: (host) async {
          final ip = _compatibleIp(host);
          if (ip != null) return [ip];
          return await InternetAddress.lookup(host)
              .then((value) => value.map((e) => e.address).toList());
        },
      ),
    );
  }

  static String? _compatibleIp(String host) {
    if (host == appApiHost) return Hoster.api();
    if (host == oauthHost) return Hoster.oauth();
    if (host == imageHost) return Hoster.iPximgNet();
    if (host == imageStaticHost) return Hoster.sPximgNet();
    return null;
  }
}
