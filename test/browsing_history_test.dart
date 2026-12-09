import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as path;
import 'package:pixez/models/browsing_history.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;
  late String databasePath;
  late Directory directory;
  final history = BrowsingHistory();

  setUp(() async {
    directory = await Directory.systemTemp.createTemp('pixez_history_');
    await databaseFactory.setDatabasesPath(directory.path);
    databasePath = path.join(directory.path, 'illustpersist.db');
  });

  tearDown(() async {
    await databaseFactory.deleteDatabase(databasePath);
    await directory.delete(recursive: true);
  });

  for (final version in [1, 2]) {
    test('migrates v$version visits with their original times', () async {
      final db = await openDatabase(
        databasePath,
        version: version,
        onCreate: (db, _) async {
          await db.execute(
            '''CREATE TABLE illustpersist (
            id INTEGER PRIMARY KEY, illust_id INTEGER, user_id INTEGER,
            picture_url TEXT, time INTEGER ${version == 2 ? ', title TEXT, user_name TEXT' : ''})''',
          );
        },
      );
      await db.insert('illustpersist', {
        'illust_id': 7,
        'user_id': 8,
        'picture_url': 'old.jpg',
        'time': 123,
        if (version == 2) 'title': 'Sketch',
        if (version == 2) 'user_name': 'Artist',
      });
      await db.close();
      final entry = (await history.entries()).single;
      expect(entry.time, 123);
      expect(entry.targetId, 7);
      expect(entry.pictureUrl, 'old.jpg');
      expect(entry.displayName, version == 2 ? 'Sketch' : '#7');
    });
  }

  test(
    'interleaves types, merges revisits and restores old and mixed backups',
    () async {
      final illust = HistoryEntry.fromJson({
        'illust_id': 7,
        'user_id': 9,
        'title': 'Sketch',
        'picture_url': '',
        'time': 10,
      });
      const artist = HistoryEntry(
        kind: HistoryKind.artist,
        targetId: 7,
        userId: 7,
        userName: 'Painter',
        pictureUrl: '',
        time: 20,
      );
      final latest = HistoryEntry.fromJson({
        ...illust.toJson(),
        'target_id': 8,
        'time': 30,
      });
      await history.save([latest, illust, artist]);
      expect((await history.entries()).map((e) => e.time), [30, 20, 10]);
      expect((await history.entries('Paint')).single.kind, HistoryKind.artist);
      expect((await history.entries('Sketch')).length, 2);
      final backup = jsonEncode(await history.entries());
      await history.clear();
      expect(await history.entries(), isEmpty);
      await history.save(
        (jsonDecode(backup) as List).cast<Map<String, dynamic>>().map(
          HistoryEntry.fromJson,
        ),
      );
      await history.save([
        HistoryEntry.fromJson({...artist.toJson(), 'time': 40}),
        artist,
      ]);
      expect((await history.entries()).map((e) => e.time), [40, 30, 10]);
      await history.delete(artist);
      expect((await history.entries()).map((e) => e.targetId), [8, 7]);
    },
  );
}
