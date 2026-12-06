import 'package:dio/dio.dart';
import 'package:pixez/network/network_mode.dart';

class PixivImageSource {
  static const String imageHost = 'i.pximg.net';

  /// The host of [source] once scheme, leading `//`, and letter case are
  /// normalized; null when it does not parse to a host.
  static String? sourceHost(String? source) {
    final trimmed = source?.trim();
    if (trimmed == null || trimmed.isEmpty) return null;
    final normalized = trimmed.startsWith('//')
        ? 'https:$trimmed'
        : trimmed.contains('://')
        ? trimmed
        : 'https://$trimmed';
    try {
      final uri = Uri.parse(normalized);
      if (uri.host.isEmpty) return null;
      return uri.host.toLowerCase();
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

    return _withSource(uri, source);
  }

  static Uri _withSource(Uri uri, String source) {
    final normalizedSource = source.startsWith('//')
        ? 'https:$source'
        : source.contains('://')
        ? source
        : 'https://$source';
    final sourceUri = Uri.parse(normalizedSource);
    if (sourceUri.host.isEmpty) return uri;

    return uri.replace(
      scheme: sourceUri.scheme.isEmpty ? uri.scheme : sourceUri.scheme,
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
