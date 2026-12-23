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

import 'dart:convert';
import 'dart:io';

import 'package:bot_toast/bot_toast.dart';
import 'package:fluent_ui/fluent_ui.dart';
import 'package:flutter/services.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:path/path.dart' as Path;
import 'package:path_provider/path_provider.dart';
import 'package:pixez/document_plugin.dart';
import 'package:pixez/er/leader.dart';
import 'package:pixez/er/lprinter.dart';
import 'package:pixez/exts.dart';
import 'package:pixez/fluent/component/context_menu.dart';
import 'package:pixez/fluent/component/painter_avatar.dart';
import 'package:pixez/fluent/component/pixiv_image.dart';
import 'package:pixez/fluent/component/selectable_html.dart';
import 'package:pixez/fluent/page/comment/comment_page.dart';
import 'package:pixez/fluent/page/novel/component/novel_bookmark_button.dart';
import 'package:pixez/fluent/page/novel/search/novel_result_page.dart';
import 'package:pixez/fluent/page/novel/series/novel_series_page.dart';
import 'package:pixez/fluent/page/novel/user/novel_users_page.dart';
import 'package:pixez/page/novel/viewer/image_text.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/models/ban_tag.dart';
import 'package:pixez/models/novel_recom_response.dart';
import 'package:pixez/models/novel_web_response.dart';
import 'package:pixez/page/comment/comment_page.dart' show CommentArtWorkType;
import 'package:pixez/page/novel/viewer/novel_store.dart';
import 'package:pixez/store/mute_store.dart';
import 'package:pixez/store/user_setting.dart';
import 'package:pixez_saf/pixez_saf.dart';
import 'package:pixez_text_processing/pixez_text_processing.dart';
import 'package:share_plus/share_plus.dart';

class NovelViewerPage extends ConsumerStatefulWidget {
  final int id;
  final Novel? novel;

  const NovelViewerPage({Key? key, required this.id, this.novel})
    : super(key: key);

  @override
  _NovelViewerPageState createState() => _NovelViewerPageState();
}

class _NovelViewerPageState extends ConsumerState<NovelViewerPage> {
  ScrollController? _controller;
  late NovelStore _novelStore;
  NovelState _novelState = const NovelState();
  double _localOffset = 0.0;
  bool supportTranslate = false;
  int _currentPage = 0;
  NovelSpansGenerator novelSpansGenerator = NovelSpansGenerator();

  Future<void> initMethod() async {
    if (!Platform.isAndroid) return;
    bool results = await SupportorPlugin.processText();
    if (mounted) {
      setState(() {
        supportTranslate = results;
      });
    }
  }

  @override
  void initState() {
    super.initState();
    _novelStore = ref.read(
      novelStoreProvider(widget.id, widget.novel).notifier,
    );
    ref.listenManual(
      novelStoreProvider(
        widget.id,
        widget.novel,
      ).select((state) => state.bookedOffset),
      (previous, next) {
        LPrinter.d("jump to $next");
        _controller?.jumpTo(next);
      },
    );
    Future.microtask(() => _novelStore.fetch());
    initMethod();
  }

  @override
  void dispose() {
    if (_novelState.positionBooked) {
      _novelStore.bookPosition(_localOffset);
    }
    _controller?.dispose();
    super.dispose();
  }

  final double leading = 0.9;
  final double textLineHeight = 2;
  final double fontSize = 16;
  TextStyle? _textStyle;

  @override
  Widget build(BuildContext context) {
    final userSetting = ref.watch(userSettingProvider);
    _novelState = ref.watch(novelStoreProvider(widget.id, widget.novel));
    _textStyle = FluentTheme.of(context).typography.body!
        .copyWith(fontSize: userSetting.novelFontsize);
    if (_novelState.errorMessage != null) {
      return _buildErrorContent(context);
    }
    if (_novelState.novelTextResponse != null && _novelState.novel != null) {
      if (_controller == null) {
        LPrinter.d("init Controller ${_novelState.bookedOffset}");
        _controller = ScrollController(
          initialScrollOffset: _novelState.bookedOffset,
        );
        _controller?.addListener(() {
          if (_controller!.hasClients) _localOffset = _controller!.offset;
        });
      }
      return ScaffoldPage(
        header: _buildHeaderBar(context),
        content: _buildBody(context),
      );
    }
    return ScaffoldPage(
      header: PageHeader(title: const SizedBox.shrink()),
      content: const Center(child: ProgressRing()),
    );
  }

  Widget _buildErrorContent(BuildContext context) {
    return ScaffoldPage(
      header: PageHeader(title: const SizedBox.shrink()),
      content: SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.max,
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.all(8.0),
              child: Center(
                child: Text(
                  ':(',
                  style: FluentTheme.of(context).typography.titleLarge,
                ),
              ),
            ),
            Button(
              onPressed: () {
                _novelStore.fetch();
              },
              child: Text(I18n.of(context).retry),
            ),
            Padding(
              padding: const EdgeInsets.all(16.0),
              child: Text('${_novelState.errorMessage}'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBody(BuildContext context) {
    final pageCount = _novelState.spans.length;
    final safePage = pageCount == 0
        ? 0
        : _currentPage.clamp(0, pageCount - 1);
    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: EdgeInsets.zero,
            controller: _controller,
            children: [
              _buildHeader(context),
              if (pageCount > 0)
                _buildSpanText(context, safePage, _novelState.spans),
              Container(height: 16 + MediaQuery.of(context).padding.bottom),
            ],
          ),
        ),
        if (pageCount > 1) _buildPaginationBar(context, safePage, pageCount),
      ],
    );
  }

  Widget _buildHeaderBar(BuildContext context) {
    final i18n = I18n.of(context);
    final nav = _novelState.novelTextResponse?.seriesNavigation;
    final prevNovel = nav?.prevNovel;
    final nextNovel = nav?.nextNovel;
    return PageHeader(
      title: Text(
        _novelState.novel?.title ??
            _novelState.novelTextResponse!.text.length.toString(),
        style: FluentTheme.of(context).typography.subtitle,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      commandBar: CommandBar(
        mainAxisAlignment: MainAxisAlignment.end,
        primaryItems: [
          CommandBarBuilderItem(
            builder: (context, mode, w) =>
                NovelBookmarkButton(novel: _novelState.novel!),
            wrappedItem: CommandBarButton(
              icon: const Icon(FluentIcons.single_bookmark),
              label: Text(i18n.bookmark),
              onPressed: null,
            ),
          ),
          CommandBarButton(
            icon: Tooltip(
              message: _novelState.positionBooked ? i18n.delete : i18n.history,
              child: Icon(
                FluentIcons.history,
                color: FluentTheme.of(context).typography.body!.color!
                    .withAlpha(_novelState.positionBooked ? 225 : 120),
              ),
            ),
            label: Text(
              _novelState.positionBooked ? i18n.delete : i18n.history,
            ),
            onPressed: () {
              if (_novelState.positionBooked) {
                _novelStore.deleteBookPosition();
              } else {
                _novelStore.bookPosition(_controller!.offset);
              }
            },
          ),
          CommandBarButton(
            icon: Tooltip(
              message: i18n.view_comment,
              child: const Icon(FluentIcons.comment),
            ),
            label: Text(
              '${i18n.view_comment}(${_novelState.novel?.totalComments ?? 0})',
            ),
            onPressed: () {
              Leader.push(
                context,
                CommentPage(id: widget.id, type: CommentArtWorkType.NOVEL),
                icon: const Icon(FluentIcons.comment),
                title: Text(i18n.view_comment),
              );
            },
          ),
          if (prevNovel != null)
            CommandBarButton(
              icon: Tooltip(
                message: prevNovel.title ?? i18n.pre,
                child: const Icon(FluentIcons.previous),
              ),
              label: Text(i18n.pre),
              onPressed: prevNovel.viewable
                  ? () {
                      Navigator.of(
                        context,
                        rootNavigator: true,
                      ).pushReplacement(
                        FluentPageRoute(
                          builder: (BuildContext context) =>
                              NovelViewerPage(id: prevNovel.id),
                        ),
                      );
                    }
                  : null,
            ),
          if (nextNovel != null)
            CommandBarButton(
              icon: Tooltip(
                message: nextNovel.title ?? i18n.next,
                child: const Icon(FluentIcons.next),
              ),
              label: Text(i18n.next),
              onPressed: nextNovel.viewable
                  ? () {
                      Navigator.of(
                        context,
                        rootNavigator: true,
                      ).pushReplacement(
                        FluentPageRoute(
                          builder: (BuildContext context) =>
                              NovelViewerPage(id: nextNovel.id),
                        ),
                      );
                    }
                  : null,
            ),
          CommandBarButton(
            icon: Tooltip(
              message: i18n.export,
              child: const Icon(FluentIcons.save),
            ),
            label: Text(i18n.export),
            onPressed: _export,
          ),
          CommandBarButton(
            icon: Tooltip(
              message: i18n.setting,
              child: const Icon(FluentIcons.settings),
            ),
            label: Text(i18n.setting),
            onPressed: () {
              _showSettings(context);
            },
          ),
          CommandBarButton(
            icon: Tooltip(
              message: i18n.share,
              child: const Icon(FluentIcons.share),
            ),
            label: Text(i18n.share),
            onPressed: () {
              final box = context.findRenderObject() as RenderBox?;
              final pos = box != null
                  ? box.localToGlobal(Offset.zero) & box.size
                  : null;
              final link =
                  "https://www.pixiv.net/novel/show.php?id=${widget.id}";
              SharePlus.instance.share(
                ShareParams(text: link, sharePositionOrigin: pos),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildPaginationBar(
    BuildContext context,
    int currentPage,
    int pageCount,
  ) {
    final i18n = I18n.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
      decoration: BoxDecoration(
        color: FluentTheme.of(context).micaBackgroundColor,
        border: Border(
          top: BorderSide(
            color: FluentTheme.of(context).resources.dividerStrokeColorDefault,
          ),
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Tooltip(
            message: i18n.pre,
            child: IconButton(
              icon: const Icon(FluentIcons.chevron_left),
              onPressed: currentPage > 0
                  ? () => _goToPage(currentPage - 1)
                  : null,
            ),
          ),
          Flexible(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (var i = 0; i < pageCount; i++) ...[
                    const SizedBox(width: 4),
                    if (i == currentPage)
                      FilledButton(
                        onPressed: () {},
                        child: Text('${i + 1}'),
                      )
                    else
                      Button(
                        onPressed: () => _goToPage(i),
                        child: Text('${i + 1}'),
                      ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(width: 4),
          Tooltip(
            message: i18n.next,
            child: IconButton(
              icon: const Icon(FluentIcons.chevron_right),
              onPressed: currentPage < pageCount - 1
                  ? () => _goToPage(currentPage + 1)
                  : null,
            ),
          ),
        ],
      ),
    );
  }

  void _goToPage(int page) {
    setState(() {
      _currentPage = page;
    });
    _controller?.jumpTo(0);
  }

  Widget _buildSpanText(
    BuildContext context,
    int index,
    List<NovelSpansData> spanDatas,
  ) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16.0),
      child: SelectionArea(
        child: Text.rich(
          novelSpansGenerator.novelSpansDatatoInlineSpan(
            context,
            spanDatas[index],
          ),
          style: _textStyle,
          textHeightBehavior: const TextHeightBehavior(
            applyHeightToLastDescent: true,
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    final theme = FluentTheme.of(context);
    return Padding(
      padding: EdgeInsets.only(
        top: MediaQuery.of(context).padding.top + 12,
        left: 16.0,
        right: 16.0,
        bottom: 8.0,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 140,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(6.0),
                  child: PixivImage(_novelState.novel!.imageUrls.medium),
                ),
              ),
              const SizedBox(width: 20),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      "${_novelState.novel!.title}",
                      style: theme.typography.subtitle,
                    ),
                    const SizedBox(height: 6),
                    GestureDetector(
                      onTap: () {
                        Leader.push(
                          context,
                          NovelUsersPage(id: _novelState.novel!.user.id),
                          icon: const Icon(FluentIcons.contact),
                          title: Text(_novelState.novel!.user.name),
                        );
                      },
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          PainterAvatar(
                            url:
                                _novelState.novel!.user.profileImageUrls.medium,
                            id: _novelState.novel!.user.id,
                            size: const Size(24, 24),
                            onTap: () {
                              Leader.push(
                                context,
                                NovelUsersPage(id: _novelState.novel!.user.id),
                                icon: const Icon(FluentIcons.contact),
                                title: Text(_novelState.novel!.user.name),
                              );
                            },
                          ),
                          const SizedBox(width: 8),
                          Text(
                            _novelState.novel!.user.name,
                            style: theme.typography.bodyStrong,
                          ),
                        ],
                      ),
                    ),
                    if (_novelState.novel?.series.id != null) ...[
                      const SizedBox(height: 4),
                      HyperlinkButton(
                        onPressed: () {
                          Leader.push(
                            context,
                            NovelSeriesPage(_novelState.novel!.series.id!),
                            icon: const Icon(FluentIcons.reading_mode),
                            title: Text(_novelState.novel!.series.title ?? ''),
                          );
                        },
                        child: Text(
                          "Series:${_novelState.novel!.series.title}",
                          style: theme.typography.bodyStrong,
                        ),
                      ),
                    ],
                    const SizedBox(height: 6),
                    _buildNumItem(_novelState.novel!),
                    const SizedBox(height: 4),
                    Text(
                      "${_novelState.novel!.createDate}",
                      style: theme.typography.caption,
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 6,
                      runSpacing: 4,
                      children: [
                        if (_novelState.novel!.NovelAIType == 2)
                          Text(
                            "${I18n.of(context).ai_generated}",
                            style: theme.typography.caption!.copyWith(
                              color: theme.accentColor,
                            ),
                          ),
                        for (var f in _novelState.novel!.tags)
                          buildRow(context, f),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          if ((_novelState.novel?.caption ?? '').isNotEmpty) ...[
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: Card(
                borderRadius: BorderRadius.circular(8.0),
                child: Padding(
                  padding: const EdgeInsets.all(8.0),
                  child: SelectionArea(
                    child: SelectableHtml(
                      data: _novelState.novel?.caption ?? "",
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _showSettings(BuildContext context) async {
    await showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setB) {
            return ContentDialog(
              title: Text(I18n.of(context).setting),
              content: Row(
                mainAxisSize: MainAxisSize.max,
                children: [
                  const Icon(FluentIcons.font_size),
                  const SizedBox(width: 12),
                  Text(_textStyle!.fontSize!.toInt().toString()),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Slider(
                      min: 8,
                      max: 32,
                      value: _textStyle!.fontSize!.clamp(8, 32),
                      onChanged: (v) {
                        setB(() {
                          _textStyle = _textStyle!.copyWith(fontSize: v);
                        });
                        ref
                            .read(userSettingProvider.notifier)
                            .setNovelFontsizeWithoutSave(v);
                      },
                    ),
                  ),
                ],
              ),
              actions: [
                FilledButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: Text(I18n.of(context).ok),
                ),
              ],
            );
          },
        );
      },
    );
    ref
        .read(userSettingProvider.notifier)
        .setNovelFontsize(_textStyle!.fontSize!);
  }

  Widget buildRow(BuildContext context, Tag f) {
    final theme = FluentTheme.of(context);
    return ContextMenu(
      items: [
        MenuFlyoutItem(
          leading: const Icon(FluentIcons.copy),
          text: Text(I18n.of(context).copy),
          onPressed: () async {
            await Clipboard.setData(ClipboardData(text: f.name));
            BotToast.showText(text: I18n.of(context).copied_to_clipboard);
          },
        ),
        MenuFlyoutItem(
          leading: const Icon(FluentIcons.blocked),
          text: Text(I18n.of(context).ban),
          onPressed: () async {
            await ref
                .read(muteStoreProvider.notifier)
                .insertBanTag(
                  BanTagPersist(
                    name: f.name,
                    translateName: f.translatedName ?? "",
                  ),
                );
            if (context.mounted) {
              BotToast.showText(text: I18n.of(context).ban);
            }
          },
        ),
      ],
      child: GestureDetector(
        onTap: () {
          Leader.push(
            context,
            NovelResultPage(
              word: f.name,
              translatedName: f.translatedName ?? "",
            ),
            icon: const Icon(FluentIcons.search),
            title: Text(f.name),
          );
        },
        child: RichText(
          textAlign: TextAlign.center,
          text: TextSpan(
            text: "#${f.name}",
            children: [
              TextSpan(text: " ", style: theme.typography.caption),
              TextSpan(
                text: "${f.translatedName ?? "~"}",
                style: theme.typography.caption,
              ),
            ],
            style: theme.typography.caption!.copyWith(color: theme.accentColor),
          ),
        ),
      ),
    );
  }

  Widget _buildNumItem(Novel novel) {
    final accent = FluentTheme.of(context).accentColor;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 4),
      child: Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 2,
        runSpacing: 0,
        children: [
          Text(I18n.of(context).total_bookmark),
          Text("${novel.totalBookmarks}", style: TextStyle(color: accent)),
          Padding(
            padding: const EdgeInsets.only(left: 8.0),
            child: Text(I18n.of(context).total_view),
          ),
          Text("${novel.totalView}", style: TextStyle(color: accent)),
        ],
      ),
    );
  }

  Widget buildListTile(BuildContext dialogContext, PrevNovel? series) {
    if (series == null) return const ListTile(title: Text("no more"));
    return ListTile(
      title: Text(
        series.title ?? series.contentOrder,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      ),
      onPressed: series.viewable
          ? () {
              Navigator.of(dialogContext).pop();
              Navigator.of(context, rootNavigator: true).pushReplacement(
                FluentPageRoute(
                  builder: (BuildContext context) =>
                      NovelViewerPage(id: series.id),
                ),
              );
            }
          : null,
    );
  }

  void _export() async {
    if (_novelState.novelTextResponse == null) return;
    if (Platform.isAndroid) {
      final data = _novelState.novelTextResponse!.text;
      final uri = await SAFPlugin.createFile(
        "${_novelState.novel!.title.trim().toLegal()}.txt",
        "application/txt",
      );
      await SAFPlugin.writeUri(uri!, utf8.encode(data));
      BotToast.showText(text: "export success");
    } else if (Platform.isIOS) {
      final path = await getApplicationDocumentsDirectory();
      final dirPath = Path.join(path.path, "novel_export");
      final dir = Directory(dirPath);
      if (!dir.existsSync()) {
        dir.createSync(recursive: true);
      }
      final allPath = Path.join(dirPath, "All");
      final allDir = Directory(allPath);
      if (!allDir.existsSync()) {
        allDir.createSync(recursive: true);
      }
      final novelDirPath = Path.join(
        dirPath,
        _novelState.novel!.title.trim().toLegal(),
      );
      final novelDir = Directory(novelDirPath);
      if (!novelDir.existsSync()) {
        novelDir.createSync(recursive: true);
      }
      final fileInAllPath = Path.join(
        allPath,
        "${_novelState.novel!.title.trim().toLegal()}.txt",
      );
      final filePath = Path.join(novelDirPath, "${_novelState.novel!.id}.txt");
      final resultFile = File(filePath);
      final data = _novelState.novelTextResponse!.text;
      resultFile.writeAsStringSync(data);
      File(fileInAllPath).writeAsStringSync(data);
      LPrinter.d("path: $filePath");
      BotToast.showText(text: "export ${filePath}");
    } else {
      final data = _novelState.novelTextResponse!.text;
      final fileName = "${_novelState.novel!.title.trim().toLegal()}.txt";
      final saved = await DocumentPlugin.openSave(
        Uint8List.fromList(utf8.encode(data)),
        fileName,
      );
      if (saved == true) {
        BotToast.showText(text: "export success");
      }
    }
  }
}
