import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pixez_gif/pixez_gif.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('GIF codec sends frame delays and decodes the native result', () async {
    const channel = BasicMessageChannel<Object?>(
      'dev.flutter.pigeon.pixez_gif.GifApi.encodeGif',
      GifApi.pigeonChannelCodec,
    );
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    addTearDown(() => messenger.setMockDecodedMessageHandler(channel, null));

    Object? reply = <Object?>['/cache/encoded.gif'];
    messenger.setMockDecodedMessageHandler(channel, (message) async {
      expect(message, [
        '/cache/frames',
        80,
        [80, 120],
      ]);
      return reply;
    });

    final api = GifApi();
    Future<String?> encode() => api.encodeGif('/cache/frames', 80, [80, 120]);
    expect(await encode(), '/cache/encoded.gif');

    reply = <Object?>[null];
    expect(await encode(), isNull);

    reply = <Object?>['ENCODE_FAILED', 'GIF encoding failed', null];
    await expectLater(
      encode(),
      throwsA(
        isA<PlatformException>().having(
          (error) => error.code,
          'code',
          'ENCODE_FAILED',
        ),
      ),
    );
  });
}
