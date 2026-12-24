import 'package:sqflite/sqflite.dart';

/// migrations بالترتيب: العنصر i ينقل القاعدة من إصدار i إلى i+1.
/// لا تعدّل migration اتنشرت؛ أضف واحدة جديدة، ولا تستخدم DROP لبيانات المستخدم.
final List<List<String>> chatMigrations = [
  ['CREATE TABLE messages(id INTEGER PRIMARY KEY AUTOINCREMENT, me INTEGER NOT NULL, text TEXT NOT NULL, ts INTEGER NOT NULL)'],
];

Future<Database> openChatDb(DatabaseFactory f, String path, List<List<String>> migrations) {
  Future<void> run(Database db, int from, int to) async {
    for (var i = from; i < to; i++) {
      for (final sql in migrations[i]) {
        await db.execute(sql);
      }
    }
  }

  return f.openDatabase(path,
      options: OpenDatabaseOptions(version: migrations.length, onCreate: (db, v) => run(db, 0, v), onUpgrade: run));
}

class ChatDb {
  Database? _db;
  Future<Database> get _open async => _db ??= await openChatDb(databaseFactory, '${await getDatabasesPath()}/gymlog_ai.db', chatMigrations);

  Future<void> add(bool me, String text) async {
    try {
      await (await _open).insert('messages', {'me': me ? 1 : 0, 'text': text, 'ts': DateTime.now().millisecondsSinceEpoch});
    } catch (_) {}
  }

  Future<List<(bool, String)>> recent([int n = 40]) async {
    try {
      final r = await (await _open).query('messages', orderBy: 'id DESC', limit: n);
      return [for (final m in r.reversed) (m['me'] == 1, m['text'] as String)];
    } catch (_) {
      return [];
    }
  }
}

final chatDb = ChatDb();
