import 'package:ratel_orm/ratel_orm.dart';
import 'package:ratel_orm/sqlite.dart';
import 'package:test/test.dart';

import '../support/fixtures/repositories/person_repository.dart';
import '../support/sqlite_test_library.dart';
import '../support/test_entities.dart';

void main() {
  setUpAll(SqliteTestLibrary.useSystemLibrary);
  TestEntities.install();

  group('build', () {
    test('Postgres quotes identifiers and parameterizes values', () {
      final built = Query.from('users')
          .select(['id', 'name'])
          .where('age', '>', 18)
          .orderBy('name')
          .limit(10)
          .offset(5)
          .build(const PostgresDialect());
      expect(
        built.sql,
        'SELECT "id", "name" FROM "users" WHERE "age" > @p0 '
        'ORDER BY "name" ASC LIMIT 10 OFFSET 5',
      );
      expect(built.parameters, {'p0': 18});
    });

    test('combines AND/OR conditions in order', () {
      final built = Query.from('t')
          .where('a', '=', 1)
          .orWhere('b', '=', 2)
          .where('c', '>', 3)
          .build(const PostgresDialect());
      expect(
        built.sql,
        'SELECT * FROM "t" WHERE "a" = @p0 OR "b" = @p1 AND "c" > @p2',
      );
      expect(built.parameters, {'p0': 1, 'p1': 2, 'p2': 3});
    });

    for (final dialect in const [PostgresDialect(), SqliteDialect()]) {
      test('${dialect.runtimeType} binds every value of whereIn', () {
        final built = Query.from('t')
            .where('a', '=', 1)
            .whereIn('b', {2, 3})
            .orWhereIn('c', ['x'])
            .where('d', '>', 4)
            .build(dialect);
        expect(
          built.sql,
          'SELECT * FROM "t" WHERE "a" = @p0 AND "b" IN (@p1, @p2) '
          'OR "c" IN (@p3) AND "d" > @p4',
        );
        expect(
          built.parameters,
          {'p0': 1, 'p1': 2, 'p2': 3, 'p3': 'x', 'p4': 4},
        );
      });

      test('${dialect.runtimeType} matches nothing for an empty whereIn', () {
        final built = Query.from('t')
            .whereIn('a', [])
            .orWhereIn('b', [])
            .where('c', '=', 1)
            .build(dialect);
        expect(
          built.sql,
          'SELECT * FROM "t" WHERE 1 = 0 OR 1 = 0 AND "c" = @p0',
        );
        expect(built.parameters, {'p0': 1});
      });
    }

    test('whereIn keeps the values it was given', () {
      final values = [1, 2];
      final query = Query.from('t').whereIn('a', values);
      values.clear();
      expect(
          query.build(const PostgresDialect()).parameters, {'p0': 1, 'p1': 2});
    });

    test('reports the selected columns', () {
      expect(Query.from('t').columns, isEmpty);
      expect(Query.from('t').select(['a']).select(['b']).columns, ['a', 'b']);
    });
  });

  test('runs a built query end-to-end via repository.find (SQLite)', () async {
    final driver = SqliteDriver.memory();
    await driver.open();
    await driver.query(
      'CREATE TABLE person (id INTEGER PRIMARY KEY, name TEXT, age INTEGER)',
    );
    await driver
        .query("INSERT INTO person (id, name, age) VALUES (1, 'ann', 30)");
    await driver
        .query("INSERT INTO person (id, name, age) VALUES (2, 'bob', 20)");
    await driver
        .query("INSERT INTO person (id, name, age) VALUES (3, 'cid', 40)");

    final adults = await PersonRepository(driver)
        .find(Query.from('person').where('age', '>=', 30).orderBy('name'));

    expect(adults.map((p) => p.name).toList(), ['ann', 'cid']);
    expect(adults.map((p) => p.age).toList(), [30, 40]);
    await driver.close();
  });
}
