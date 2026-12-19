import 'dart:io';

import 'package:bot_toast/bot_toast.dart';
import 'package:flutter/gestures.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:photo_view/photo_view.dart';
import 'package:photo_view/photo_view_gallery.dart';
import 'package:pixez/clipboard_plugin.dart';
import 'package:pixez/component/pixiv_image.dart';
import 'package:pixez/translation/manga_reader_translation.dart';
import 'package:pixez/models/illust.dart';
import 'package:pixez/page/picture/illust_store.dart';
import 'package:pixez/store/save_store.dart';
import 'package:pixez/store/user_setting.dart';
import 'package:pixez/translation/reader_translation.dart';
import 'package:pixez/translation/translation_service.dart';
import 'package:pixez/utils/haptic_util.dart';
import 'package:share_plus/share_plus.dart';
import 'package:path/path.dart' show join, basenameWithoutExtension;

class PhotoZoomPage extends ConsumerStatefulWidget {
  final int index;
  final Illusts illusts;

  const PhotoZoomPage({Key? key, required this.index, required this.illusts})
    : super(key: key);

  @override
  ConsumerState<PhotoZoomPage> createState() => _PhotoZoomPageState();
}

class _PhotoZoomPageState extends ConsumerState<PhotoZoomPage> {
  late Illusts _illusts;
  int _index = 0;
  late final PageController _pageController;
  ReaderTranslation<Uint8List>? _translation;

  @override
  void initState() {
    _loadSource = ref.read(userSettingProvider).zoomQuality == 1;
    _illusts = widget.illusts;
    _index = widget.index;
    nowUrl = _illusts.pageCount == 1
        ? (_loadSource
              ? _illusts.metaSinglePage!.originalImageUrl!
              : _illusts.imageUrls.large)
        : (_loadSource
              ? _illusts.metaPages[_index].imageUrls!.original
              : _illusts.metaPages[_index].imageUrls!.large);

    super.initState();
    _pageController = PageController(initialPage: _index);
    initCache();
    if (supportsMangaTranslation(_illusts)) {
      final translation = _translation = ReaderTranslation(
        TranslationKind.manga,
        (settings, token) =>
            translateMangaPage(mangaPageUrl(_illusts, _index), settings, token),
      );
      translation.addListener(_translationChanged);
      translation.initialize(allowAutomatic: _illusts.type == 'manga');
    }
  }

  void _translationChanged() {
    if (!mounted) return;
    setState(() {});
    if (_translation?.error case final message?) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    }
  }

  ImageProvider _pageImage(String url, int index) {
    final bytes = index == _index ? _translation?.result : null;
    return bytes == null ? PixivProvider.url(url) : MemoryImage(bytes);
  }

  Widget _withTranslationControl(Widget image) {
    final translation = _translation;
    if (translation == null) return image;
    return Stack(
      fit: StackFit.expand,
      children: [
        image,
        Positioned(
          top: 0,
          right: 8,
          child: SafeArea(
            child: MangaTranslateButton(
              label: mangaTranslationLabel(translation),
              onPressed: () async {
                if (!translation.settings.configured(TranslationKind.manga)) {
                  await openMangaTranslationSettings(this.context);
                  if (mounted)
                    await translation.initialize(allowAutomatic: false);
                } else if (translation.error != null) {
                  translation.reload();
                } else {
                  translation.toggle();
                }
              },
            ),
          ),
        ),
      ],
    );
  }

  @override
  void dispose() {
    _translation?.dispose();
    _pageController.dispose();
    if (_fullScreen)
      SystemChrome.setEnabledSystemUIMode(
        SystemUiMode.manual,
        overlays: SystemUiOverlay.values,
      );
    super.dispose();
  }

  initCache() async {
    var fileInfo = await pixivCacheManager!.getFileFromCache(nowUrl);
    if (mounted)
      setState(() {
        shareShow = fileInfo != null;
      });
  }

  @override
  Widget build(BuildContext context) {
    return Builder(
      builder: (context) {
        if (_illusts.pageCount == 1) {
          final url = _loadSource
              ? _illusts.metaSinglePage!.originalImageUrl!
              : _illusts.imageUrls.large;
          return Scaffold(
            extendBody: true,
            extendBodyBehindAppBar: true,
            backgroundColor: Colors.black,
            bottomNavigationBar: _buildBottom(context),
            body: _withTranslationControl(
              PhotoView(
                filterQuality: FilterQuality.high,
                initialScale: PhotoViewComputedScale.contained,
                heroAttributes: PhotoViewHeroAttributes(tag: url),
                imageProvider: _pageImage(url, 0),
                loadingBuilder: (context, event) => _buildLoading(event),
              ),
            ),
          );
        } else {
          return Scaffold(
            extendBody: true,
            bottomNavigationBar: _buildBottom(context),
            extendBodyBehindAppBar: true,
            backgroundColor: Colors.black,
            body: _withTranslationControl(
              ScrollConfiguration(
                // Flutter excludes mouse from dragDevices by default (#1308).
                behavior: ScrollConfiguration.of(context).copyWith(
                  dragDevices: {
                    PointerDeviceKind.touch,
                    PointerDeviceKind.stylus,
                    PointerDeviceKind.invertedStylus,
                    PointerDeviceKind.trackpad,
                    PointerDeviceKind.mouse,
                  },
                ),
                child: PhotoViewGallery.builder(
                  scrollPhysics: const BouncingScrollPhysics(),
                  pageController: _pageController,
                  builder: (BuildContext context, int index) {
                    final url = _loadSource
                        ? _illusts.metaPages[index].imageUrls!.original
                        : _illusts.metaPages[index].imageUrls!.large;
                    return PhotoViewGalleryPageOptions(
                      imageProvider: _pageImage(url, index),
                      initialScale: PhotoViewComputedScale.contained,
                      heroAttributes: PhotoViewHeroAttributes(tag: url),
                      filterQuality: FilterQuality.high,
                    );
                  },
                  itemCount: _illusts.metaPages.length,
                  onPageChanged: (index) async {
                    nowUrl = _loadSource
                        ? _illusts.metaPages[index].imageUrls!.original
                        : _illusts.metaPages[index].imageUrls!.large;
                    setState(() {
                      _index = index;
                      shareShow = false;
                    });
                    _translation?.reload(
                      delay: const Duration(milliseconds: 500),
                    );
                    var file = await pixivCacheManager!.getFileFromCache(
                      nowUrl,
                    );
                    if (file != null && mounted)
                      setState(() {
                        shareShow = true;
                      });
                  },
                  loadingBuilder: (context, event) => _buildLoading(event),
                ),
              ),
            ),
          );
        }
      },
    );
  }

  String nowUrl = "";

  bool show = false;
  bool shareShow = false;
  bool _loadSource = false;
  bool _fullScreen = false;

  Widget _buildBottom(BuildContext context) {
    if (_fullScreen) {
      return BottomAppBar(
        color: Colors.transparent,
        child: Row(
          children: [
            IconButton(
              onPressed: () {
                setState(() {
                  _fullScreen = false;
                });
                SystemChrome.setEnabledSystemUIMode(
                  SystemUiMode.manual,
                  overlays: SystemUiOverlay.values,
                );
              },
              icon: Icon(
                Icons.fullscreen_exit,
                color: Colors.white.withValues(alpha: 0.5),
              ),
            ),
          ],
        ),
      );
    }
    return BottomAppBar(
      color: Colors.transparent,
      child: Visibility(
        visible: true,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Row(
              children: [
                IconButton(
                  iconSize: 16,
                  icon: Icon(Icons.photo_library_outlined, color: Colors.white),
                  onPressed: () {},
                ),
                Text(
                  "${_index + 1}/${widget.illusts.pageCount}",
                  style: Theme.of(context).textTheme.bodyLarge!
                      .copyWith(color: Colors.white),
                ),
              ],
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                IconButton(
                  icon: Icon(Icons.arrow_back, color: Colors.white),
                  onPressed: () async {
                    Navigator.of(context).pop();
                  },
                ),
                IconButton(
                  icon: Icon(Icons.fullscreen, color: Colors.white),
                  onPressed: () {
                    setState(() {
                      _fullScreen = true;
                    });
                    SystemChrome.setEnabledSystemUIMode(
                      SystemUiMode.manual,
                      overlays: [],
                    );
                  },
                ),
                if (ClipboardPlugin.supported)
                  IconButton(
                    icon: Icon(Icons.copy, color: Colors.white),
                    onPressed: () =>
                        ClipboardPlugin.copy(context, _illusts, _index),
                  ),
                GestureDetector(
                  child: IconButton(
                    icon: Icon(Icons.save_alt, color: Colors.white),
                    onPressed: () {
                      if (_illusts.metaPages.isNotEmpty) {
                        ref
                            .read(saveStoreProvider)
                            .saveImage(widget.illusts, index: _index);
                      } else {
                        ref.read(saveStoreProvider).saveImage(widget.illusts);
                      }
                      final setting = ref.read(userSettingProvider);
                      final provider = illustStoreProvider(
                        widget.illusts.id,
                        widget.illusts,
                      );
                      if (setting.starAfterSave &&
                          (ref.read(provider).state == 0)) {
                        ref
                            .read(provider.notifier)
                            .star(
                              restrict: setting.defaultPrivateLike
                                  ? "private"
                                  : "public",
                            );
                      }
                    },
                  ),
                  onLongPress: () async {
                    HapticUtil.heavy();
                    if (_illusts.metaPages.isNotEmpty) {
                      ref
                          .read(saveStoreProvider)
                          .saveImage(widget.illusts, index: _index);
                    } else {
                      ref.read(saveStoreProvider).saveImage(widget.illusts);
                    }
                  },
                ),
                AnimatedOpacity(
                  opacity: shareShow ? 1 : 0.5,
                  duration: Duration(milliseconds: 500),
                  child: Builder(
                    builder: (context) {
                      return IconButton(
                        icon: Icon(Icons.share, color: Colors.white),
                        onPressed: () async {
                          var file = await pixivCacheManager!.getFileFromCache(
                            nowUrl,
                          );
                          if (file != null) {
                            String targetPath = join(
                              (await getTemporaryDirectory()).path,
                              "share_cache",
                              basenameWithoutExtension(file.file.path) +
                                  (nowUrl.endsWith(".png") ? ".png" : ".jpg"),
                            );
                            File targetFile = new File(targetPath);
                            if (!targetFile.existsSync()) {
                              targetFile.createSync(recursive: true);
                            }
                            file.file.copySync(targetPath);
                            final box =
                                context.findRenderObject() as RenderBox?;
                            SharePlus.instance.share(
                              ShareParams(
                                files: [XFile(targetPath)],
                                sharePositionOrigin:
                                    box!.localToGlobal(Offset.zero) & box.size,
                              ),
                            );
                          } else {
                            BotToast.showText(text: "can not find image cache");
                          }
                        },
                      );
                    },
                  ),
                ),
                IconButton(
                  icon: Icon(
                    !_loadSource ? Icons.hd_outlined : Icons.hd,
                    color: Colors.white,
                  ),
                  onPressed: () {
                    setState(() {
                      _loadSource = !_loadSource;
                    });
                  },
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Center _buildLoading(ImageChunkEvent? event) {
    double value = event == null || event.expectedTotalBytes == null
        ? 0
        : event.cumulativeBytesLoaded / event.expectedTotalBytes!;
    if (value == 1.0) {
      Future.delayed(Duration(milliseconds: 500), () {
        if (mounted) {
          setState(() {
            shareShow = true;
          });
        }
      });
    }
    return Center(
      child: Container(
        width: 20.0,
        height: 20.0,
        child: CircularProgressIndicator(value: value),
      ),
    );
  }
}
