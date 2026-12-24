import 'package:flutter_test/flutter_test.dart';
import 'package:pixez/models/novel_persist.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

NovelPersist entry(int novelId, int time) => NovelPersist(
  id: 1,
  novelId: novelId,
  userId: 42,
  pictureUrl: '',
  title: 'Novel $novelId',
  userName: 'Author',
  time: time,
);

void main() {
  late NovelPersistProvider provider;
  setUp(() async {
    sqfliteFfiInit();
    final db = await databaseFactoryFfi.openDatabase(inMemoryDatabasePath);
    addTearDown(db.close);
    await db.execute('''CREATE TABLE Novelpersist (
      id INTEGER PRIMARY KEY, novel_id INTEGER NOT NULL, user_id INTEGER NOT NULL,
      picture_url TEXT NOT NULL, title TEXT NOT NULL, user_name TEXT NOT NULL,
      time INTEGER NOT NULL CHECK(time >= 0))''');
    provider = NovelPersistProvider()..db = db;
    await provider.insert(entry(10, 50));
  });

  test(
    'repeated imports keep the latest visit and ignore backup row IDs',
    () async {
      final backup = [entry(10, 20), entry(11, 35), entry(11, 30)];
      await provider.mergeHistory(backup);
      await provider.mergeHistory(backup.reversed);
      final rows = await provider.getAllAccount();
      expect(rows.map((row) => (row.novelId, row.time)), [(10, 50), (11, 35)]);
      expect(rows.first.id, 1);
      await provider.mergeHistory([entry(11, 60)]);
      final updated = await provider.getAccount(11);
      expect(updated?.time, 60);
      expect(updated?.id, rows.last.id);
    },
  );

  test('failed insert rolls back earlier updates', () async {
    await expectLater(
      provider.mergeHistory([entry(10, 60), entry(11, -1)]),
      throwsA(isA<DatabaseException>()),
    );
    expect((await provider.getAllAccount()).single.time, 50);
  });
}
