enum NetworkMode {
  compat('compat'),
  ech('ech'),
  http3('http3'),
  standard('standard');

  const NetworkMode(this.code);

  final String code;

  static const List<NetworkMode> selectableValues = [
    NetworkMode.ech,
    NetworkMode.http3,
    NetworkMode.compat,
    NetworkMode.standard,
  ];

  static NetworkMode fromCode(String? code) {
    for (final mode in NetworkMode.values) {
      if (mode.code == code) return mode;
    }
    return NetworkMode.standard;
  }

  /// Compatibility and ECH also send the login WebView through the local proxy.
  /// HTTP/3 talks to Pixiv directly and does not use that proxy.
  bool get usesCompatibleConnection =>
      this == NetworkMode.compat || this == NetworkMode.ech;

  /// Requests should use the app HTTP client instead of the platform stack.
  bool get usesAppTransport => this != NetworkMode.standard;

  bool get allowsImageSource => this != NetworkMode.standard;
}
