import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymlog/ai/chat_db.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  test('migration تحافظ على السجلات', () async {
    sqfliteFfiInit();
    final dir = Directory.systemTemp.createTempSync('db');
    final path = '${dir.path}/t.db';
    var db = await openChatDb(databaseFactoryFfi, path, chatMigrations);
    await db.insert('messages', {'me': 1, 'text': 'قديم', 'ts': 1});
    await db.close();
    db = await openChatDb(databaseFactoryFfi, path, [...chatMigrations, ['ALTER TABLE messages ADD COLUMN source TEXT']]);
    expect((await db.query('messages')).single['text'], 'قديم');
    expect(await db.getVersion(), chatMigrations.length + 1);
    await db.close();
    dir.deleteSync(recursive: true);
  });
}
