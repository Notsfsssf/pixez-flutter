import 'dart:async';
import 'dart:io';

import 'package:bot_toast/bot_toast.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:pixez/component/pixiv_image.dart';
import 'package:pixez/er/hoster.dart';
import 'package:pixez/er/pixiv_image_source.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/er/app_container.dart';
import 'package:pixez/store/user_setting.dart';
import 'package:pixez/models/illust.dart';
import 'package:pixez_clipboard/pixez_clipboard.dart';

class ClipboardPlugin {
  static final supported = Platform.isWindows || Platform.isLinux;
  static final _api = ClipboardApi();

  static Future<void> copyImageFromByteArray(Uint8List data) =>
      _api.copyImageFromByteArray(data);

  static Future<void> copy(
    BuildContext context,
    Illusts illusts,
    int index,
  ) async {
    final url = _getImageUrl(illusts, index);
    assert(url != null);

    // TODO: i18n
    BotToast.showText(text: 'Copying to clipboard...');
    try {
      final image = await _downloadImage(url!);

      await copyImageFromByteArray(image);

      BotToast.showText(text: I18n.of(context).copied_to_clipboard);
    } catch (e) {
      debugPrint(e.toString());
      BotToast.showText(text: e.toString());
    }
  }

  static Future<Uint8List> _downloadImage(String url) async {
    assert(pixivCacheManager != null);
    final userSetting = appContainer.read(userSettingProvider);
    final sourceUrl = PixivImageSource.resolve(
      url,
      networkMode: userSetting.networkMode,
      pictureSource: userSetting.pictureSource,
    );

    final image =
        await pixivCacheManager!.getFileFromCache(sourceUrl) ??
        await pixivCacheManager!.downloadFile(
          sourceUrl,
          authHeaders: Hoster.header(),
        );

    return await image.file.readAsBytes();
  }

  static String? _getImageUrl(Illusts illusts, int index) {
    final loadSource = appContainer.read(userSettingProvider).zoomQuality == 1;
    if (illusts.pageCount == 1) {
      return loadSource
          ? illusts.metaSinglePage?.originalImageUrl
          : illusts.imageUrls.large;
    } else {
      return loadSource
          ? illusts.metaPages[index].imageUrls?.original
          : illusts.metaPages[index].imageUrls?.large;
    }
  }
}
