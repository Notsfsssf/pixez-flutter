import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pixez/component/pixiv_image.dart';
import 'package:pixez/er/hoster.dart';
import 'package:pixez/models/illust.dart';
import 'package:pixez/page/hello/setting/translation_settings_page.dart';

import 'reader_translation.dart';
import 'translation_service.dart';

bool supportsMangaTranslation(Illusts? artwork) =>
    defaultTargetPlatform == TargetPlatform.android &&
    artwork != null &&
    artwork.type != 'ugoira';

String mangaPageUrl(Illusts artwork, int index) => artwork.pageCount == 1
    ? artwork.imageUrls.large
    : artwork.metaPages[index].imageUrls?.large ?? '';

Future<Uint8List> translateMangaPage(
  String url,
  TranslationSettings settings,
  CancelToken token,
) {
  if (url.isEmpty) throw const TranslationFailure('无法读取这一页的图片地址');
  return TranslationService.instance.manga(
    url,
    () =>
        pixivCacheManager!.getSingleFile(url, headers: Hoster.header(url: url)),
    settings,
    token,
  );
}

String mangaTranslationLabel(ReaderTranslation<Uint8List> reader) {
  if (reader.busy) return '取消翻译';
  if (reader.error != null) return '重试翻译';
  return reader.enabled ? '查看原图' : '翻译本页';
}

class MangaTranslateButton extends StatelessWidget {
  const MangaTranslateButton({
    super.key,
    required this.onPressed,
    this.label = '翻译本页',
  });

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => FilledButton.icon(
    style: FilledButton.styleFrom(
      backgroundColor: const Color(0xEE24242B),
      foregroundColor: Colors.white,
    ),
    icon: const Icon(Icons.translate, size: 18),
    label: Text(label),
    onPressed: onPressed,
  );
}

/// The continuous reader builds adjacent pages before they enter the viewport.
/// Resolve the visible page on tap, using the image pane's own scroll viewport.
class MangaDetailTranslation {
  final _pages = <_MangaDetailImageState>{};
  final activeUrl = ValueNotifier<String?>(null);
  late final reader = ReaderTranslation<Uint8List>(
    TranslationKind.manga,
    (settings, token) => translateMangaPage(activeUrl.value!, settings, token),
  );
  bool _opening = false;
  bool _disposed = false;

  Widget image(Illusts artwork, int index, Widget original) {
    if (!supportsMangaTranslation(artwork)) return original;
    final url = mangaPageUrl(artwork, index);
    return _MangaDetailImage(
      key: ValueKey((artwork.id, index, url)),
      owner: this,
      url: url,
      index: index,
      original: original,
    );
  }

  Widget button(ScrollController scroll) => ListenableBuilder(
    listenable: Listenable.merge([scroll, reader]),
    builder: (context, _) {
      final current =
          reader.enabled && _visiblePage()?.widget.url == activeUrl.value;
      return MangaTranslateButton(
        label: current ? mangaTranslationLabel(reader) : '翻译本页',
        onPressed: () => activate(context),
      );
    },
  );

  _MangaDetailImageState? _visiblePage() {
    _MangaDetailImageState? selected;
    var bestHeight = 0.0;
    for (final page in _pages) {
      final height = page.visibleHeight;
      if (height > bestHeight) {
        selected = page;
        bestHeight = height;
      }
    }
    return selected;
  }

  Future<void> activate(BuildContext context) async {
    if (_opening) return;
    final selected = _visiblePage();
    if (selected == null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('请滚动到要翻译的漫画页')));
      return;
    }
    final page = selected.widget;
    if (activeUrl.value == page.url && reader.enabled && reader.error == null) {
      reader.toggle();
      activeUrl.value = null;
      return;
    }
    _opening = true;
    try {
      await reader.initialize(allowAutomatic: false);
      if (_disposed ||
          !context.mounted ||
          !selected.mounted ||
          selected.visibleHeight <= 0)
        return;
      if (reader.error case final error?) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error)));
        return;
      }
      if (!reader.settings.configured(TranslationKind.manga)) {
        await openMangaTranslationSettings(context);
        return;
      }
      activeUrl.value = page.url;
      reader.toggle();
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text('正在翻译第 ${page.index + 1} 页'),
            duration: const Duration(seconds: 1),
          ),
        );
    } finally {
      _opening = false;
    }
  }

  void dispose() {
    _disposed = true;
    reader.dispose();
    activeUrl.dispose();
  }
}

Future<void> openMangaTranslationSettings(BuildContext context) =>
    Navigator.push<void>(
      context,
      MaterialPageRoute(builder: (_) => const TranslationSettingsPage()),
    );

class _MangaDetailImage extends StatefulWidget {
  const _MangaDetailImage({
    super.key,
    required this.owner,
    required this.url,
    required this.index,
    required this.original,
  });
  final MangaDetailTranslation owner;
  final String url;
  final int index;
  final Widget original;

  @override
  State<_MangaDetailImage> createState() => _MangaDetailImageState();
}

class _MangaDetailImageState extends State<_MangaDetailImage> {
  double get visibleHeight {
    final box = context.findRenderObject();
    final pane = Scrollable.maybeOf(context)?.context.findRenderObject();
    if (box is! RenderBox ||
        pane is! RenderBox ||
        !box.attached ||
        !pane.attached ||
        !box.hasSize ||
        !pane.hasSize)
      return 0;
    final bounds = box.localToGlobal(Offset.zero, ancestor: pane) & box.size;
    final visible = bounds.intersect(Offset.zero & pane.size);
    return visible.isEmpty ? 0 : visible.height;
  }

  @override
  void initState() {
    super.initState();
    widget.owner._pages.add(this);
  }

  @override
  void dispose() {
    widget.owner._pages.remove(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final owner = widget.owner;
    return ListenableBuilder(
      listenable: Listenable.merge([owner.activeUrl, owner.reader]),
      child: widget.original,
      builder: (context, original) {
        final active = owner.activeUrl.value == widget.url;
        final bytes = active ? owner.reader.result : null;
        final error = active ? owner.reader.error : null;
        // Preserve the original image element and its measured height even
        // while the translation is decoding or switching between pages.
        return Stack(
          fit: StackFit.passthrough,
          children: [
            original!,
            if (bytes != null)
              Positioned.fill(child: Image.memory(bytes, fit: BoxFit.contain)),
            if (error != null)
              Positioned(
                left: 0,
                right: 0,
                child: Material(
                  color: Theme.of(context).colorScheme.errorContainer,
                  child: Text(error),
                ),
              ),
          ],
        );
      },
    );
  }
}
