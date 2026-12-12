import 'dart:convert';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:pixez/er/lprinter.dart';
import 'package:pixez/er/prefer.dart';
import 'package:pixez/er/sharer.dart';
import 'package:pixez/models/browsing_history.dart';
import 'package:pixez/models/illust.dart';
import 'package:pixez_saf/pixez_saf.dart';

final historyProvider = Provider((ref) => History(ref));
final historyEntriesProvider = FutureProvider.autoDispose
    .family<List<HistoryEntry>, String>((ref, word) {
      return ref.watch(historyProvider).storage.entries(word);
    });

final historyImageModeProvider = NotifierProvider<HistoryImageMode, bool>(
  HistoryImageMode.new,
);

class HistoryImageMode extends Notifier<bool> {
  static const _key = 'history_image_mode';

  @override
  bool build() => Prefer.getBool(_key) ?? false;

  Future<void> toggle() async {
    state = !state;
    await Prefer.setBool(_key, state);
  }
}

class History {
  History(this.ref);
  final Ref ref;
  final storage = BrowsingHistory();

  Future<void> recordIllust(Illusts illust, int time) => _record(
    HistoryEntry(
      kind: HistoryKind.illust,
      targetId: illust.id,
      userId: illust.user.id,
      title: illust.title,
      userName: illust.user.name,
      pictureUrl: illust.imageUrls.squareMedium,
      time: time,
    ),
  );

  Future<void> recordArtist(User artist, int time) => _record(
    HistoryEntry(
      kind: HistoryKind.artist,
      targetId: artist.id,
      userId: artist.id,
      userName: artist.name,
      pictureUrl: artist.profileImageUrls.medium,
      time: time,
    ),
  );

  Future<void> _record(HistoryEntry entry) async {
    try {
      await storage.save([entry]);
      if (ref.mounted) ref.invalidate(historyEntriesProvider);
    } catch (e) {
      LPrinter.d('Could not save browsing history: $e');
    }
  }

  Future<void> delete(HistoryEntry entry) async {
    await storage.delete(entry);
    ref.invalidate(historyEntriesProvider);
  }

  Future<void> deleteAll() async {
    await storage.clear();
    ref.invalidate(historyEntriesProvider);
  }

  Future<void> importData() async {
    final result = await SAFPlugin.openFile();
    if (result == null) return;
    final rows = jsonDecode(utf8.decode(result)) as List;
    await storage.save(
      rows.cast<Map<String, dynamic>>().map(HistoryEntry.fromJson),
    );
    ref.invalidate(historyEntriesProvider);
  }

  Future<void> exportData(BuildContext context) async {
    final entries = await storage.entries();
    final uint8List = utf8.encode(jsonEncode(entries.reversed.toList()));
    if (Platform.isIOS) {
      if (!context.mounted) return;
      await Sharer.exportUint8List(context, uint8List, 'illustpersist.json');
    } else {
      final uriStr = await SAFPlugin.createFile(
        'illustpersist.json',
        'application/json',
      );
      if (uriStr != null) await SAFPlugin.writeUri(uriStr, uint8List);
    }
  }
}
