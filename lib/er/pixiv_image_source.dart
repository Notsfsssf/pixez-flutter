import 'package:dio/dio.dart';
import 'package:pixez/network/network_mode.dart';

class PixivImageSource {
  static const String imageHost = 'i.pximg.net';
  static final _invalidCharacters = RegExp(r'[\s\\\x00-\x1f\x7f]');
  static final _domainName = RegExp(
    r'^[\p{L}\p{M}\p{N}_-]+(?:\.[\p{L}\p{M}\p{N}_-]+)*\.?$',
    unicode: true,
  );
  static final _ipv4Address = RegExp(r'^\d+(?:\.\d+){3}$');

  /// The host of [source] once scheme, leading `//`, and letter case are
  /// normalized; null when it does not parse to a host.
  static String? sourceHost(String? source) => _parseSource(source)?.host;

  static bool isValidSource(String source) {
    final uri = _parseSource(source);
    return uri != null && !uri.hasQuery && !uri.hasFragment;
  }

  static Uri? _parseSource(String? source) {
    final trimmed = source?.trim();
    if (trimmed == null ||
        trimmed.isEmpty ||
        _invalidCharacters.hasMatch(trimmed)) {
      return null;
    }
    final normalized = trimmed.startsWith('//')
        ? 'https:$trimmed'
        : trimmed.contains('://')
        ? trimmed
        : 'https://$trimmed';
    try {
      final uri = Uri.parse(normalized);
      if (!(uri.isScheme('http') || uri.isScheme('https')) ||
          uri.host.isEmpty ||
          uri.port < 1 ||
          uri.port > 65535) {
        return null;
      }
      // Uri accepts an empty port, including an incomplete `https:/host`.
      final authority = normalized
          .substring(normalized.indexOf('://') + 3)
          .split('/')
          .first;
      if (authority.endsWith(':')) return null;
      if (!uri.host.contains(':')) {
        final host = Uri.decodeComponent(uri.host);
        if (!_domainName.hasMatch(host)) return null;
        if (_ipv4Address.hasMatch(host)) Uri.parseIPv4Address(host);
      }
      return uri;
    } on FormatException {
      return null;
    }
  }

  static String resolve(
    String url, {
    required NetworkMode networkMode,
    required String? pictureSource,
  }) {
    try {
      return resolveUri(
        Uri.parse(url),
        networkMode: networkMode,
        pictureSource: pictureSource,
      ).toString();
    } catch (e) {
      return url;
    }
  }

  static Uri resolveUri(
    Uri uri, {
    required NetworkMode networkMode,
    required String? pictureSource,
  }) {
    if (!networkMode.allowsImageSource) return uri;
    if (uri.host != imageHost) return uri;

    final source = pictureSource?.trim();
    if (source == null || source.isEmpty) return uri;
    if (source == imageHost) return uri;

    final sourceUri = _parseSource(source);
    if (sourceUri == null) return uri;

    return uri.replace(
      scheme: sourceUri.scheme,
      userInfo: sourceUri.userInfo,
      host: sourceUri.host,
      port: sourceUri.hasPort ? sourceUri.port : null,
      path: _joinPaths(sourceUri.path, uri.path),
    );
  }

  static String _joinPaths(String prefix, String suffix) {
    if (prefix.isEmpty || prefix == '/') return suffix;
    if (suffix.isEmpty || suffix == '/') return prefix;
    if (prefix.endsWith('/') && suffix.startsWith('/')) {
      return prefix + suffix.substring(1);
    }
    if (!prefix.endsWith('/') && !suffix.startsWith('/')) {
      return '$prefix/$suffix';
    }
    return '$prefix$suffix';
  }
}

class PixivImageSourceInterceptor extends Interceptor {
  final NetworkMode Function() networkMode;
  final String? Function() pictureSource;

  PixivImageSourceInterceptor({
    required this.networkMode,
    required this.pictureSource,
  });

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    options.path = PixivImageSource.resolveUri(
      options.uri,
      networkMode: networkMode(),
      pictureSource: pictureSource(),
    ).toString();
    options.baseUrl = '';
    options.queryParameters.clear();
    handler.next(options);
  }
}
