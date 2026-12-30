import 'dart:io';

import 'package:ratel_orm/postgres.dart';
import 'package:ratel_orm/ratel_orm.dart';
import 'package:ratel_orm/sqlite.dart';
import 'package:ratel_orm_example/entities/comment.dart';
import 'package:ratel_orm_example/entities/note.dart';
import 'package:ratel_orm_example/repositories/comment_repository.dart';
import 'package:ratel_orm_example/repositories/note_repository.dart';
import 'package:ratel_orm_example/schema/comment_schema.dart';
import 'package:ratel_orm_example/schema/note_schema.dart';
import 'package:test/test.dart';

void main() {
  late RatelDriver driver;
  late NoteRepository notes;
  late CommentRepository comments;

  Future<void> dropTables() async {
    for (final table in ['comments', 'notes', 'ratel_migrations']) {
      await driver.query('DROP TABLE IF EXISTS $table');
    }
  }

  setUp(() async {
    driver = Platform.environment['DB_HOST'] == null
        ? SqliteDriver.memory()
        : PostgresDriver.fromEnv();
    await driver.open();
    await dropTables();
    await Migrator(driver).migrate([
      NoteSchema.migrationFor(driver),
      CommentSchema.migrationFor(driver),
    ]);
    notes = NoteRepository(driver);
    comments = CommentRepository(driver);
  });

  tearDown(() async {
    await dropTables();
    await driver.close();
  });

  test('inserts a note and reads it back by its generated id', () async {
    final createdAt = DateTime.utc(2026, 3, 4, 5, 6, 7);
    final saved = await notes.insert(Note(body: 'draft', createdAt: createdAt));

    expect(saved.id, isNotNull);
    final found = await notes.findById(saved.id!);
    expect(found!.body, 'draft');
    expect(found.createdAt.isAtSameMomentAs(createdAt), isTrue);
    expect(found.pinned, isFalse);
  });

  test('updates, queries and deletes notes', () async {
    final saved = await notes.insert(
      Note(body: 'first', createdAt: DateTime.utc(2026, 1, 1)),
    );
    final updated = await notes.update(
      Note(
        id: saved.id,
        body: 'first, edited',
        createdAt: saved.createdAt,
        pinned: true,
      ),
    );

    expect(updated!.body, 'first, edited');
    expect((await notes.pinned()).single.id, saved.id);
    expect(await notes.deleteById(saved.id!), isTrue);
    expect(await notes.findById(saved.id!), isNull);
    expect(await notes.findAll(), isEmpty);
  });

  test('loads the comments of a note only when the query includes them',
      () async {
    final note = await notes.insert(
      Note(body: 'draft', createdAt: DateTime.utc(2026, 1, 1)),
    );
    final quiet = await notes.insert(
      Note(body: 'quiet', createdAt: DateTime.utc(2026, 1, 2)),
    );
    await comments.insert(Comment(noteId: note.id!, body: 'first'));
    await comments.insert(Comment(noteId: note.id!, body: 'second'));

    expect((await notes.findById(note.id!))!.comments, isNull);
    final loaded = await notes.findAll(include: {'comments.note'});
    final byId = {for (final row in loaded) row.id: row.comments!};

    expect(byId[note.id]!.map((row) => row.body), ['first', 'second']);
    expect(byId[note.id]!.first.note!.body, 'draft');
    expect(byId[quiet.id], isEmpty);
  });
}
