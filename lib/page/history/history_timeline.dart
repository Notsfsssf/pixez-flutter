import 'dart:math' as math;

import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pixez/component/pixiv_image.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/models/browsing_history.dart';
import 'package:pixez/page/history/history_store.dart';

class HistoryTimeline extends ConsumerWidget {
  const HistoryTimeline({
    super.key,
    required this.word,
    required this.imageMode,
    required this.itemBuilder,
  });

  final String word;
  final bool imageMode;
  final Widget Function(BuildContext, HistoryEntry, Widget) itemBuilder;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final history = ref.watch(historyEntriesProvider(word));
    final dates = MaterialLocalizations.of(context);
    final use24h = MediaQuery.alwaysUse24HourFormatOf(context);
    return history.when(
      loading: () => const Center(child: CircularProgressIndicator.adaptive()),
      error: (e, _) => Center(child: Text(e.toString())),
      data: (entries) {
        if (entries.isEmpty) {
          return Center(child: Text(I18n.of(context).no_result));
        }
        DateTime dateAt(int index) =>
            DateTime.fromMillisecondsSinceEpoch(entries[index].time);
        bool startsDay(int index) =>
            index == 0 ||
            !DateUtils.isSameDay(dateAt(index), dateAt(index - 1));

        Widget item(BuildContext context, int index) {
          final entry = entries[index];
          final time = dates.formatTimeOfDay(
            TimeOfDay.fromDateTime(dateAt(index)),
            alwaysUse24HourFormat: use24h,
          );
          return KeyedSubtree(
            key: ValueKey((entry.kind, entry.targetId)),
            child: itemBuilder(
              context,
              entry,
              imageMode
                  ? _GalleryTile(entry: entry, time: time)
                  : _ListTile(entry: entry, time: time),
            ),
          );
        }

        return LayoutBuilder(
          builder: (context, constraints) {
            final columns = math.max(
              1,
              ((constraints.maxWidth - 32) / 180).round(),
            );
            // Keep partial rows within their day and build only visible thumbnails.
            final rowStarts = <int>[];
            if (imageMode) {
              for (var i = 0; i < entries.length; i++) {
                if (startsDay(i) || i - rowStarts.last == columns) {
                  rowStarts.add(i);
                }
              }
            }
            return ListView.builder(
              key: PageStorageKey(imageMode),
              padding: const EdgeInsetsDirectional.fromSTEB(16, 0, 16, 88),
              itemCount: imageMode ? rowStarts.length : entries.length,
              itemBuilder: (context, row) {
                final start = imageMode ? rowStarts[row] : row;
                final end = imageMode && row + 1 < rowStarts.length
                    ? rowStarts[row + 1]
                    : entries.length;
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (startsDay(start))
                      Padding(
                        padding: const EdgeInsetsDirectional.fromSTEB(
                          4,
                          20,
                          4,
                          6,
                        ),
                        child: Semantics(
                          header: true,
                          child: Text(
                            dates.formatFullDate(dateAt(start)),
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                        ),
                      ),
                    if (imageMode)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Row(
                          spacing: 8,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            for (var col = 0; col < columns; col++)
                              Expanded(
                                child: start + col < end
                                    ? item(context, start + col)
                                    : const SizedBox.shrink(),
                              ),
                          ],
                        ),
                      )
                    else
                      item(context, start),
                  ],
                );
              },
            );
          },
        );
      },
    );
  }
}

class _GalleryTile extends StatelessWidget {
  const _GalleryTile({required this.entry, required this.time});
  final HistoryEntry entry;
  final String time;

  @override
  Widget build(BuildContext context) {
    final labels = I18n.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AspectRatio(
          aspectRatio: 1,
          child: Stack(
            fit: StackFit.expand,
            children: [
              _Thumbnail(entry: entry),
              PositionedDirectional(
                bottom: 6,
                end: 6,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: const Color(0xBA000000),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 5,
                      vertical: 2,
                    ),
                    child: Text(
                      time,
                      style: const TextStyle(color: Colors.white, fontSize: 12),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 4),
        Row(
          spacing: 4,
          children: [
            Icon(
              entry.isArtist ? Icons.person_outline : Icons.image_outlined,
              size: 16,
              semanticLabel: entry.isArtist ? labels.painter : labels.illust,
            ),
            Expanded(
              child: Text(
                entry.displayName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _ListTile extends StatelessWidget {
  const _ListTile({required this.entry, required this.time});
  final HistoryEntry entry;
  final String time;

  @override
  Widget build(BuildContext context) {
    final labels = I18n.of(context);
    final subtitle = entry.isArtist
        ? labels.painter
        : [
            labels.illust,
            if (entry.userName?.isNotEmpty == true) entry.userName,
          ].join(' · ');
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
      child: Row(
        children: [
          SizedBox.square(dimension: 56, child: _Thumbnail(entry: entry)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  entry.displayName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 4),
                Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(time),
        ],
      ),
    );
  }
}

class _Thumbnail extends StatelessWidget {
  const _Thumbnail({required this.entry});
  final HistoryEntry entry;

  @override
  Widget build(BuildContext context) {
    final placeholder = Icon(
      entry.isArtist ? Icons.person_outline : Icons.image_outlined,
    );
    final image = ColoredBox(
      color: const Color(0x10808080),
      child: entry.pictureUrl.isEmpty
          ? placeholder
          : Image(
              image: PixivProvider.url(entry.pictureUrl),
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => placeholder,
            ),
    );
    return entry.isArtist
        ? ClipOval(child: image)
        : ClipRRect(borderRadius: BorderRadius.circular(6), child: image);
  }
}
