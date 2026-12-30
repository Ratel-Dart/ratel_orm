import 'package:ratel_orm/sqlite.dart';
import 'package:test/test.dart';

import '../support/blog_entities.dart';
import '../support/legacy_sqlite_driver.dart';
import '../support/relation_conformance.dart';
import '../support/sqlite_test_library.dart';

void main() {
  setUpAll(SqliteTestLibrary.useSystemLibrary);
  BlogEntities.install();

  final drivers = <String, SqliteDriver Function()>{
    'SQLite': SqliteDriver.memory,
    'SQLite without RETURNING': LegacySqliteDriver.new,
  };

  for (final MapEntry(key: label, value: create) in drivers.entries) {
    group(label, () {
      RelationConformance.run(
        create,
        idType: 'INTEGER PRIMARY KEY',
        codeType: 'TEXT',
      );
    });
  }
}
