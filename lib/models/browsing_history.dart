import 'package:path/path.dart' as path;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

enum HistoryKind { illust, artist }

class HistoryEntry {
  const HistoryEntry({
    required this.kind,
    required this.targetId,
    required this.userId,
    required this.pictureUrl,
    required this.time,
    this.title,
    this.userName,
  });

  final HistoryKind kind;
  final int targetId;
  final int userId;
  final String pictureUrl;
  final int time;
  final String? title;
  final String? userName;

  bool get isArtist => kind == HistoryKind.artist;
  String get displayName {
    final name = isArtist ? userName : title;
    return name == null || name.isEmpty ? '#$targetId' : name;
  }

  factory HistoryEntry.fromJson(Map<String, dynamic> json) {
    final kind = HistoryKind.values.byName(json['kind'] as String? ?? 'illust');
    return HistoryEntry(
      kind: kind,
      targetId: (json['target_id'] ?? json['illust_id']) as int,
      userId: json['user_id'] as int,
      pictureUrl: json['picture_url'] as String,
      time: json['time'] as int,
      title: json['title'] as String?,
      userName: json['user_name'] as String?,
    );
  }

  Map<String, dynamic> toJson() => {
    'kind': kind.name,
    if (isArtist) 'target_id': targetId else 'illust_id': targetId,
    'user_id': userId,
    'picture_url': pictureUrl,
    'time': time,
    'title': title,
    'user_name': userName,
  };
}

class BrowsingHistory {
  Future<Database> _open() async {
    return openDatabase(
      path.join(await getDatabasesPath(), 'illustpersist.db'),
      version: 3,
      onCreate: (db, _) => _create(db),
      onUpgrade: (db, oldVersion, _) async {
        await _create(db);
        // V1 had no title or artist name. Keep the latest visit if an older
        // database contains multiple rows for the same illustration.
        final metadata = oldVersion == 1 ? 'NULL, NULL' : 'title, user_name';
        await db.execute('''
          INSERT OR REPLACE INTO history
            (kind, target_id, user_id, picture_url, time, title, user_name)
          SELECT 'illust', illust_id, user_id, picture_url, time, $metadata
          FROM illustpersist ORDER BY time, id
        ''');
        await db.execute('DROP TABLE illustpersist');
      },
    );
  }

  Future<void> _create(Database db) async {
    await db.execute('''
      CREATE TABLE history (
        kind TEXT NOT NULL, target_id INTEGER NOT NULL,
        user_id INTEGER NOT NULL, picture_url TEXT NOT NULL,
        time INTEGER NOT NULL, title TEXT, user_name TEXT,
        PRIMARY KEY (kind, target_id)
      )
    ''');
    await db.execute('CREATE INDEX history_time ON history(time)');
  }

  Future<List<HistoryEntry>> entries([String word = '']) async {
    final db = await _open();
    final rows = await db.query(
      'history',
      where: word.isEmpty ? null : 'title LIKE ? OR user_name LIKE ?',
      whereArgs: word.isEmpty ? null : ['%$word%', '%$word%'],
      orderBy: 'time DESC, rowid DESC',
    );
    return rows.map(HistoryEntry.fromJson).toList();
  }

  Future<void> save(Iterable<HistoryEntry> entries) async {
    final db = await _open();
    final batch = db.batch();
    for (final entry in entries) {
      // Late network responses and older backups must not move a visit back.
      batch.rawInsert(
        '''
        INSERT OR REPLACE INTO history
          (kind, target_id, user_id, picture_url, time, title, user_name)
        SELECT ?, ?, ?, ?, ?, ?, ? WHERE NOT EXISTS (
          SELECT 1 FROM history WHERE kind = ? AND target_id = ? AND time > ?
        )
      ''',
        [
          entry.kind.name,
          entry.targetId,
          entry.userId,
          entry.pictureUrl,
          entry.time,
          entry.title,
          entry.userName,
          entry.kind.name,
          entry.targetId,
          entry.time,
        ],
      );
    }
    await batch.commit(noResult: true);
  }

  Future<void> delete(HistoryEntry entry) async {
    final db = await _open();
    await db.delete(
      'history',
      where: 'kind = ? AND target_id = ?',
      whereArgs: [entry.kind.name, entry.targetId],
    );
  }

  Future<void> clear() async {
    final db = await _open();
    await db.delete('history');
  }
}
