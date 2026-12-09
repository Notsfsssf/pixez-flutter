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
    required this.itemBuilder,
  });

  final String word;
  final Widget Function(BuildContext, HistoryEntry, Widget) itemBuilder;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final history = ref.watch(historyEntriesProvider(word));
    final dates = MaterialLocalizations.of(context);
    final use24h = MediaQuery.alwaysUse24HourFormatOf(context);
    final labels = I18n.of(context);
    return history.when(
      loading: () => const Center(child: CircularProgressIndicator.adaptive()),
      error: (e, _) => Center(child: Text(e.toString())),
      data: (entries) {
        if (entries.isEmpty) return Center(child: Text(labels.no_result));
        return ListView.builder(
          padding: const EdgeInsetsDirectional.fromSTEB(16, 0, 16, 88),
          itemCount: entries.length,
          itemBuilder: (context, index) {
            final entry = entries[index];
            final date = DateTime.fromMillisecondsSinceEpoch(entry.time);
            final newDay =
                index == 0 ||
                !DateUtils.isSameDay(
                  date,
                  DateTime.fromMillisecondsSinceEpoch(entries[index - 1].time),
                );
            final subtitle = entry.isArtist
                ? labels.painter
                : [
                    labels.illust,
                    if (entry.userName?.isNotEmpty == true) entry.userName,
                  ].join(' · ');
            final placeholder = Icon(
              entry.isArtist ? Icons.person_outline : Icons.image_outlined,
            );
            final item = Padding(
              padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
              child: Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(
                      entry.isArtist ? 28 : 6,
                    ),
                    child: SizedBox.square(
                      dimension: 56,
                      child: entry.pictureUrl.isEmpty
                          ? placeholder
                          : Image(
                              image: PixivProvider.url(entry.pictureUrl),
                              fit: BoxFit.cover,
                              errorBuilder: (_, _, _) => placeholder,
                            ),
                    ),
                  ),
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
                        Text(
                          subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    dates.formatTimeOfDay(
                      TimeOfDay.fromDateTime(date),
                      alwaysUse24HourFormat: use24h,
                    ),
                  ),
                ],
              ),
            );
            return Column(
              key: ValueKey((entry.kind, entry.targetId)),
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (newDay)
                  Padding(
                    padding: const EdgeInsetsDirectional.fromSTEB(4, 20, 4, 6),
                    child: Semantics(
                      header: true,
                      child: Text(
                        dates.formatFullDate(date),
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
                itemBuilder(context, entry, item),
              ],
            );
          },
        );
      },
    );
  }
}
