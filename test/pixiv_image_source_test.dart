import 'package:flutter_test/flutter_test.dart';
import 'package:pixez/er/pixiv_image_source.dart';
import 'package:pixez/network/network_mode.dart';

void main() {
  final image = Uri.parse('https://i.pximg.net/img/42.png?size=large');

  test('the editor accepts hosts, paths, and scheme-relative sources', () {
    for (final (source, expected) in [
      ('mirror.example', 'https://mirror.example/img/42.png?size=large'),
      (
        '//mirror.example/art',
        'https://mirror.example/art/img/42.png?size=large',
      ),
      ('http://[::1]:8080/art/', 'http://[::1]:8080/art/img/42.png?size=large'),
    ]) {
      expect(PixivImageSource.isValidSource(source), isTrue, reason: source);
      expect(
        PixivImageSource.resolveUri(
          image,
          networkMode: NetworkMode.ech,
          pictureSource: source,
        ),
        Uri.parse(expected),
      );
    }
  });

  test('previously saved source URLs retain their host and path prefix', () {
    const legacy = 'https://old.example:8443/art?ignored=1#top';
    expect(PixivImageSource.isValidSource(legacy), isFalse);
    expect(
      PixivImageSource.resolveUri(
        image,
        networkMode: NetworkMode.compat,
        pictureSource: legacy,
      ),
      Uri.parse('https://old.example:8443/art/img/42.png?size=large'),
    );
  });
}
