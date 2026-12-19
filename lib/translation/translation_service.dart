import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:image/image.dart' as image;
import 'package:shared_preferences/shared_preferences.dart';

import 'niutrans_client.dart';
import 'novel_translation_client.dart';

export 'novel_translation_client.dart' show NovelTranslator;

export 'niutrans_client.dart' show NiuTextApi, TranslationFailure;

enum TranslationKind { novel, manga }

class TranslationSettings {
  const TranslationSettings({
    this.novelProvider = NovelTranslator.niuTrans,
    this.providerKeys = const {},
    this.azureRegion = '',
    this.textKey = '',
    this.textApi = NiuTextApi.pro,
    this.textAppId = '',
    this.imageAppId = '',
    this.imageKey = '',
    this.autoNovel = false,
    this.autoManga = false,
  });

  final NovelTranslator novelProvider;
  final Map<NovelTranslator, String> providerKeys;
  final String azureRegion;
  final String textKey;

  String get selectedTextKey => novelProvider == NovelTranslator.niuTrans
      ? textKey
      : providerKeys[novelProvider] ?? '';

  String get textCacheScope => novelProvider == NovelTranslator.niuTrans
      ? '${textApi.name}\u0000$textAppId'
      : '${novelProvider.name}\u0000ja-zh-Hans';
  final NiuTextApi textApi;
  final String textAppId;
  final String imageAppId;
  final String imageKey;
  final bool autoNovel;
  final bool autoManga;

  bool configured(TranslationKind kind) => switch (kind) {
    TranslationKind.novel =>
      selectedTextKey.isNotEmpty &&
          (novelProvider != NovelTranslator.niuTrans ||
              textApi != NiuTextApi.flash ||
              textAppId.isNotEmpty),
    TranslationKind.manga => imageAppId.isNotEmpty && imageKey.isNotEmpty,
  };

  bool automatic(TranslationKind kind) =>
      configured(kind) &&
      switch (kind) {
        TranslationKind.novel => autoNovel,
        TranslationKind.manga => autoManga,
      };

  static const _storage = FlutterSecureStorage();
  static final _prefs = SharedPreferencesAsync();
  static const _credentialsKey = 'niutrans_credentials_v1';
  static const _novelPreference = 'niutrans_auto_novel';
  static const _mangaPreference = 'niutrans_auto_manga';

  static Future<TranslationSettings> load() async {
    final saved = await _storage.read(key: _credentialsKey);
    final data = saved == null
        ? <String, dynamic>{}
        : jsonDecode(saved) as Map<String, dynamic>;
    return TranslationSettings(
      novelProvider:
          NovelTranslator.values
              .where((p) => p.name == data['novelProvider'])
              .firstOrNull ??
          NovelTranslator.niuTrans,
      providerKeys: {
        for (final provider in NovelTranslator.values)
          if (provider != NovelTranslator.niuTrans &&
              data[provider.name] is String)
            provider: data[provider.name] as String,
      },
      azureRegion: data['azureRegion'] as String? ?? '',
      textKey: data['textKey'] as String? ?? '',
      textApi:
          NiuTextApi.values
              .where((api) => api.name == data['textApi'])
              .firstOrNull ??
          NiuTextApi.pro,
      textAppId: data['textAppId'] as String? ?? '',
      imageAppId: data['imageAppId'] as String? ?? '',
      imageKey: data['imageKey'] as String? ?? '',
      autoNovel: await _prefs.getBool(_novelPreference) ?? false,
      autoManga: await _prefs.getBool(_mangaPreference) ?? false,
    );
  }

  Future<void> save() async {
    if (novelProvider == NovelTranslator.niuTrans &&
        providerKeys.values.every((key) => key.isEmpty) &&
        azureRegion.isEmpty &&
        textKey.isEmpty &&
        textAppId.isEmpty &&
        imageKey.isEmpty &&
        imageAppId.isEmpty) {
      await _storage.delete(key: _credentialsKey);
    } else {
      await _storage.write(
        key: _credentialsKey,
        value: jsonEncode({
          'novelProvider': novelProvider.name,
          for (final entry in providerKeys.entries) entry.key.name: entry.value,
          'azureRegion': azureRegion,
          'textKey': textKey,
          'textApi': textApi.name,
          'textAppId': textAppId,
          'imageAppId': imageAppId,
          'imageKey': imageKey,
        }),
      );
    }
    await _prefs.setBool(_novelPreference, automatic(TranslationKind.novel));
    await _prefs.setBool(_mangaPreference, automatic(TranslationKind.manga));
  }
}

class TranslationService {
  TranslationService._();

  static final instance = TranslationService._();
  final _client = NiuTransClient();
  final _novelClient = NovelTranslationClient();
  final _textCache = CacheManager(
    Config('niutrans_text_v1', maxNrOfCacheObjects: 650),
  );
  final _imageCache = CacheManager(
    Config('niutrans_image_v1', maxNrOfCacheObjects: 60),
  );

  String _cacheKey(String value) =>
      sha256.convert(utf8.encode(value)).toString();

  Future<String> testText(TranslationSettings settings, CancelToken token) =>
      _requestText('こんにちは。', settings, token);

  Future<String> _requestText(
    String source,
    TranslationSettings settings,
    CancelToken token,
  ) => settings.novelProvider == NovelTranslator.niuTrans
      ? _client.translateText(
          source,
          settings.textKey,
          token,
          api: settings.textApi,
          appId: settings.textAppId,
        )
      : _novelClient.translate(
          settings.novelProvider,
          source,
          settings.selectedTextKey,
          token,
          region: settings.azureRegion,
        );

  Future<String> text(
    String source,
    TranslationSettings settings,
    CancelToken token,
  ) async {
    final result = StringBuffer();
    for (final chunk in translationChunks(source)) {
      _checkCancelled(token);
      final trimmed = chunk.trim();
      if (trimmed.isEmpty) {
        result.write(chunk);
        continue;
      }
      final key = _cacheKey('${settings.textCacheScope}\u0000$trimmed');
      final cached = await _readCache(
        _textCache,
        key,
        (file) => file.readAsString(),
      );
      _checkCancelled(token);
      final translated = cached ?? await _requestText(trimmed, settings, token);
      if (cached == null) {
        await _writeCache(
          _textCache,
          key,
          Uint8List.fromList(utf8.encode(translated)),
          'txt',
        );
      }
      final start = chunk.indexOf(trimmed);
      result
        ..write(chunk.substring(0, start))
        ..write(translated)
        ..write(chunk.substring(start + trimmed.length));
    }
    return result.toString();
  }

  Future<Uint8List> manga(
    String url,
    Future<File> Function() getOriginal,
    TranslationSettings settings,
    CancelToken token,
  ) async {
    final key = _cacheKey(url);
    final cached = await _readCache(
      _imageCache,
      key,
      (file) => file.readAsBytes(),
    );
    _checkCancelled(token);
    if (cached != null && cached.isNotEmpty) return cached;
    final file = await getOriginal();
    _checkCancelled(token);
    final input = await compute(_prepareImage, file.path);
    _checkCancelled(token);
    final translated = await _client.translateImage(
      input,
      settings.imageAppId,
      settings.imageKey,
      token,
    );
    await _writeCache(_imageCache, key, translated, 'img');
    return translated;
  }

  static Future<T?> _readCache<T>(
    CacheManager cache,
    String key,
    Future<T> Function(File) read,
  ) async {
    try {
      final entry = await cache.getFileFromCache(key);
      return entry == null ? null : await read(entry.file);
    } catch (_) {
      return null;
    }
  }

  static Future<void> _writeCache(
    CacheManager cache,
    String key,
    Uint8List data,
    String extension,
  ) async {
    try {
      await cache.putFile(key, data, fileExtension: extension);
    } catch (_) {
      // A full or unavailable cache does not prevent reading a fresh result.
    }
  }

  static void _checkCancelled(CancelToken token) {
    if (token.isCancelled) throw token.cancelError!;
  }
}

Future<Uint8List> _prepareImage(String path) async {
  final source = await image.decodeImageFile(path);
  if (source == null) throw const TranslationFailure('无法读取这一页漫画');
  var converted = image.bakeOrientation(source);
  if (converted.width > 2048 || converted.height > 2048) {
    converted = image.copyResize(
      converted,
      width: converted.width >= converted.height ? 2048 : null,
      height: converted.height > converted.width ? 2048 : null,
      interpolation: image.Interpolation.average,
    );
  }
  if (converted.width < 128 || converted.height < 128) {
    throw const TranslationFailure('这一页的图片尺寸小牛暂不支持');
  }
  return image.encodeJpg(converted, quality: 91);
}
