/*
 * Copyright (C) 2020. by perol_notsf, All rights reserved
 *
 * This program is free software: you can redistribute it and/or modify it under
 * the terms of the GNU General Public License as published by the Free Software
 * Foundation, either version 3 of the License, or (at your option) any later version.
 *
 * This program is distributed in the hope that it will be useful, but WITHOUT ANY
 * WARRANTY; without even the implied warranty of MERCHANTABILITY or FITNESS
 * FOR A PARTICULAR PURPOSE.  See the GNU General Public License for more details.
 *
 * You should have received a copy of the GNU General Public License along with
 * this program. If not, see <http://www.gnu.org/licenses/>.
 *
 */

import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pixez/er/hoster.dart';
import 'package:pixez/component/pixiv_image.dart';
import 'package:pixez/er/leader.dart';
import 'package:pixez/er/lprinter.dart';
import 'package:pixez/er/pixiv_image_source.dart';
import 'package:pixez/er/app_container.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/models/illust.dart';
import 'package:pixez/models/novel_web_response.dart';
import 'package:pixez/network/api_client.dart';
import 'package:pixez/page/picture/illust_lighting_page.dart';
import 'package:pixez/store/save_store.dart';
import 'package:pixez/store/user_setting.dart';
import 'package:url_launcher/url_launcher_string.dart';

//这一堆都是专门给小说特殊约定写的
//🎵 EGOIST - Lovely Icecream Princess Sweetie
//[uploadedimage:123456]
class UploadedImageSpan extends WidgetSpan {
  final String imageUrl;

  UploadedImageSpan(this.imageUrl)
    : super(
        child: Builder(
          builder: (context) {
            return GestureDetector(
              onLongPress: () async {
                final action = await showDialog<String>(
                  context: context,
                  builder: (context) {
                    return SimpleDialog(
                      children: <Widget>[
                        SimpleDialogOption(
                          onPressed: () {
                            Navigator.of(context).pop('save');
                          },
                          child: Text(I18n.of(context).save),
                        ),
                        SimpleDialogOption(
                          onPressed: () {
                            Navigator.of(context).pop();
                          },
                          child: Text(I18n.of(context).cancel),
                        ),
                      ],
                    );
                  },
                );
                if (action == 'save' && context.mounted) {
                  await _saveUploadedImage(context, imageUrl);
                }
              },
              child: Container(child: PixivImage(imageUrl)),
            );
          },
        ),
      );

  static Future<void> _saveUploadedImage(
    BuildContext context,
    String url,
  ) async {
    try {
      final userSetting = appContainer.read(userSettingProvider);
      final sourceUrl = PixivImageSource.resolve(
        url,
        networkMode: userSetting.networkMode,
        pictureSource: userSetting.pictureSource,
      );
      final fileInfo = await pixivCacheManager?.getFileFromCache(sourceUrl);
      final bytes = fileInfo?.file.readAsBytesSync();
      final Uint8List data;
      if (bytes != null) {
        data = bytes;
      } else {
        final dio = Dio();
        final response = await dio.get<List<int>>(
          sourceUrl,
          options: Options(
            responseType: ResponseType.bytes,
            headers: {...Hoster.header(url: url)},
          ),
        );
        final list = response.data;
        if (list == null || list.isEmpty) {
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text(I18n.of(context).failed)));
          return;
        }
        data = Uint8List.fromList(list);
      }

      final uri = Uri.tryParse(url);
      String fileName = (uri != null && uri.pathSegments.isNotEmpty)
          ? uri.pathSegments.last
          : '';
      if (fileName.isEmpty) {
        fileName = 'uploaded_${DateTime.now().millisecondsSinceEpoch}.jpg';
      } else if (!fileName.contains('.')) {
        fileName = '$fileName.jpg';
      }

      await appContainer
          .read(saveStoreProvider)
          .saveToGalleryWithUser(data, 'novel', 0, 0, fileName);
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(I18n.of(context).saved)));
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(I18n.of(context).failed)));
      }
    }
  }
}

//[pixivimage:12551-1]
class PixivImageSpan extends WidgetSpan {
  final int id;
  final int targetIndex;
  final String actualText;
  final NovelIllusts? illusts;

  static Future<Illusts?> _getData(int id) async {
    try {
      Response response = await apiClient.getIllustDetail(id);
      final result = Illusts.fromJson(response.data['illust']);
      return result;
    } catch (e) {
      print(e);
    }
    return null;
  }

  PixivImageSpan(this.id, this.targetIndex, this.actualText, this.illusts)
    : super(
        child: Builder(
          builder: (context) {
            return Container(
              child: (illusts != null)
                  ? Padding(
                      padding: const EdgeInsets.all(16.0),
                      child: PixivImage(
                        illusts.illust.images.medium ??
                            illusts.illust.images.original ??
                            illusts.illust.images.small!,
                      ),
                    )
                  : FutureBuilder(
                      future: _getData(id),
                      builder:
                          (
                            BuildContext context,
                            AsyncSnapshot<Illusts?> snapshot,
                          ) {
                            if (snapshot.connectionState ==
                                    ConnectionState.done &&
                                snapshot.data != null)
                              return Padding(
                                padding: const EdgeInsets.all(16.0),
                                child: targetIndex != 0
                                    ? PixivImage(
                                        snapshot
                                            .data!
                                            .metaPages[targetIndex]
                                            .imageUrls!
                                            .medium,
                                      )
                                    : PixivImage(
                                        snapshot.data!.imageUrls.medium,
                                      ),
                              );

                            return Container();
                          },
                    ),
            );
          },
        ),
      );
}

// (newpage)
// [chapter:本章标题]
// [pixlvimage:作品1]
// [jump:链接目标的页面編号]
// [[jumpuri:标题 ＞ 链接目标的URL]]
// [[rb:汉宇＞假名]]
// [uploadedimage:123456]
class NovelSpansGenerator {
  List<NovelSpansData> buildSpans(NovelWebResponse webResponse) {
    final source = webResponse.text;
    try {
      String nowStr = '';
      bool spanCollectStart = false;
      List<NovelSpansData> result = [];
      for (var i = 0; i < source.length; i++) {
        final posStr = source[i];
        if (posStr == '[') {
          if (nowStr.isEmpty) {
            nowStr = posStr;
            spanCollectStart = true;
          } else {
            if (nowStr == '[') {
              spanCollectStart = true;
              nowStr += posStr;
            } else {
              result.add(NovelSpansData(NovelSpansType.normal, nowStr));
              nowStr = posStr;
              spanCollectStart = true;
            }
          }
        } else if (posStr == ']') {
          if (nowStr.startsWith("[[")) {
            if (nowStr.endsWith("]")) {
              spanCollectStart = false;
              nowStr += posStr;
              result.add(_parseText(nowStr, webResponse));
              nowStr = '';
            } else {
              nowStr += posStr;
            }
          } else {
            spanCollectStart = false;
            nowStr += posStr;
            result.add(_parseText(nowStr, webResponse));
            nowStr = '';
          }
        } else if (spanCollectStart) {
          nowStr += posStr;
        } else {
          nowStr += posStr;
        }
      }
      if (nowStr.isNotEmpty) {
        result.add(NovelSpansData(NovelSpansType.normal, nowStr));
      }
      print(result);
      return result;
    } catch (e) {
      print(e);
    }
    return [NovelSpansData(NovelSpansType.normal, source)];
  }

  RegExp linkRegex = RegExp(r'https?://\S+');

  NovelSpansData _parseText(String spanStr, NovelWebResponse webResponse) {
    if (spanStr.startsWith('[newpage]')) {
      return NovelSpansData(NovelSpansType.newPage, "");
    } else if (spanStr.startsWith('[chapter:')) {
      final title = spanStr.replaceAll('[chapter:', '').replaceAll(']', '');
      return NovelSpansData(NovelSpansType.normal, title);
    } else if (spanStr.startsWith('[pixivimage:')) {
      final String key = spanStr;
      final flag = '[pixivimage:';
      String now = key.substring(flag.length, key.indexOf("]"));
      int trueId = 0;
      int targetIndex = 0;
      if (now.contains('-')) {
        trueId = int.tryParse(now.split('-').first)!;
        targetIndex = int.tryParse(now.split('-').last)!;
      }
      final illust = webResponse.illusts?[now];
      return PixivImageSpanData(trueId, targetIndex, key, illust!);
    } else if (spanStr.startsWith("[uploadedimage:")) {
      final String key = spanStr.toString();
      final flag = '[uploadedimage:';
      LPrinter.d(key);
      String now = key.substring(flag.length, key.indexOf("]"));
      final image = webResponse.images?[now];
      final url =
          image?.urls.the128X128 ??
          image?.urls.the1200X1200 ??
          image?.urls.original;
      if (url != null) {
        return NovelSpansData(NovelSpansType.uploadedImage, url);
      } else {
        return NovelSpansData(NovelSpansType.normal, now);
      }
    } else if (spanStr.startsWith('[[jumpuri:')) {
      final String key = spanStr.toString();
      final flag = '[[jumpuri:';
      LPrinter.d(key);
      String now = key.substring(flag.length, key.indexOf("]"));
      Iterable<RegExpMatch> matches = linkRegex.allMatches(now);
      final matchLink = matches.firstOrNull;
      if (matchLink != null) {
        final link = matchLink.group(0);
        if (link != null) {
          final uri = Uri.tryParse(link);
          if (uri != null && uri.host.contains("pixiv.net")) {
            return NovelSpansData(NovelSpansType.jumpUri, link);
          }
        }
        return NovelSpansData(NovelSpansType.normal, now);
      } else {
        return NovelSpansData(NovelSpansType.normal, now);
      }
    } else if (spanStr.startsWith('[[rb:')) {
      final String key = spanStr.toString();
      final flag = '[[rb:';
      final contentText = key
          .replaceAll(flag, '')
          .replaceAll(']', '')
          .split('>');
      final resultText = '${contentText.first}(${contentText.last})';
      return NovelSpansData(NovelSpansType.normal, resultText);
    } else {
      return NovelSpansData(NovelSpansType.normal, spanStr);
    }
  }

  InlineSpan novelSpansDatatoInlineSpan(
    BuildContext context,
    NovelSpansData data,
  ) {
    if (data.type == NovelSpansType.newPage) {
      return WidgetSpan(
        child: Container(child: Center(child: Text(''))),
      );
    } else if (data.type == NovelSpansType.jumpUri) {
      return TextSpan(
        text: data.text,
        style: TextStyle(color: Theme.of(context).colorScheme.primary),
        recognizer: TapGestureRecognizer()
          ..onTap = () async {
            final open = await showDialog(
              context: context,
              builder: (context) {
                return AlertDialog(
                  title: Text("External link"),
                  content: SelectionArea(child: Text(data.text)),
                  actions: [
                    TextButton(
                      onPressed: () {
                        Navigator.of(context).pop("open");
                      },
                      child: Text("Open"),
                    ),
                    TextButton(
                      onPressed: () {
                        Navigator.of(context).pop();
                      },
                      child: Text(I18n.of(context).cancel),
                    ),
                  ],
                );
              },
            );
            if (open == "open") {
              launchUrlString(data.text);
            }
          },
      );
    } else if (data is PixivImageSpanData) {
      final trueId = data.illustId;
      final targetIndex = data.targetIndex;
      final illust = data.illust;
      final key = data.text;

      return TextSpan(
        children: [PixivImageSpan(trueId, targetIndex, key, illust)],
        recognizer: TapGestureRecognizer()
          ..onTap = () {
            Leader.push(context, IllustLightingPage(id: trueId));
          },
      );
    } else if (data.type == NovelSpansType.uploadedImage) {
      return UploadedImageSpan(data.text);
    }
    return TextSpan(text: data.text);
  }
}

enum NovelSpansType { normal, newPage, pixivImage, uploadedImage, jumpUri, rb }

class NovelSpansData {
  final NovelSpansType type;
  final String text;

  NovelSpansData(this.type, this.text);
}

class PixivImageSpanData extends NovelSpansData {
  final int illustId;
  final int targetIndex;
  final NovelIllusts illust;

  PixivImageSpanData(this.illustId, this.targetIndex, String text, this.illust)
    : super(NovelSpansType.pixivImage, text);
}
