import 'dart:typed_data';

import 'package:ratel_orm/ratel_orm.dart';
import 'package:ratel_orm/runtime.dart';
import 'package:ratel_orm/sqlite.dart';
import 'package:ratel_orm/src/repository/include_tree.dart';
import 'package:ratel_orm/src/repository/relation_loader.dart';
import 'package:ratel_orm/src/runtime/entity_catalog.dart';
import 'package:test/test.dart';

import '../support/fixtures/definitions/comment_definition.dart';
import '../support/fixtures/definitions/post_definition.dart';
import '../support/fixtures/definitions/user_definition.dart';
import '../support/fixtures/entities/post.dart';
import '../support/fixtures/entities/user.dart';
import '../support/recording_fake_driver.dart';
import '../support/sqlite_test_library.dart';

void main() {
  setUpAll(SqliteTestLibrary.useSystemLibrary);

  final catalog = EntityCatalog.of(EntityManifest(entities: [
    EntityDefinition<User>(
      name: 'User',
      table: 'users',
      columns: UserDefinition.value.columns,
      relations: UserDefinition.value.relations,
      fromRow: (row) => User(
        name: row.text('name'),
        posts: row.entitiesOrNull<Post>('posts'),
      ),
      toRow: UserDefinition.value.toRow,
    ),
    EntityDefinition<Post>(
      name: 'Post',
      table: 'posts',
      columns: PostDefinition.value.columns,
      relations: PostDefinition.value.relations,
      fromRow: (row) => Post(
        title: row.text('title'),
        authorId: 0,
        author: row.entityOrNull<User>('author'),
      ),
      toRow: PostDefinition.value.toRow,
    ),
    CommentDefinition.value,
  ]));

  Future<List<T>> load<T extends Object>(
    RatelDriver driver,
    List<Map<String, Object?>> rows,
    Set<String> include,
  ) async {
    final entity = catalog.lookup(T)!;
    final loaded = await RelationLoader(driver)
        .load(entity, rows, IncludeTree.of(catalog, entity, include));
    return loaded.cast<T>();
  }

  Map<String, Object?> post(Object? authorId, {Object id = 1}) =>
      {'id': id, 'title': 'post $id', 'author_id': authorId};

  Map<String, Object?> user(Object id, String name) => {'id': id, 'name': name};

  Future<SqliteDriver> linked({
    required String idType,
    required String id,
    required String keyType,
    required String key,
  }) async {
    final driver = SqliteDriver.memory();
    await driver.open();
    addTearDown(driver.close);
    await driver.query('PRAGMA foreign_keys = ON');
    await driver.query('CREATE TABLE users (id $idType PRIMARY KEY, name)');
    await driver.query(
      'CREATE TABLE posts (id INTEGER PRIMARY KEY, title TEXT, '
      'author_id $keyType REFERENCES users (id))',
    );
    await driver.query("INSERT INTO users VALUES ($id, 'ada')");
    await driver.query("INSERT INTO posts VALUES (1, 'a', $key)");
    return driver;
  }

  Matcher refuses(String relation, String row, String column, String given) =>
      throwsA(isA<MappingException>().having(
        (error) => error.message,
        'message',
        'Cannot include $relation: the query matched a $row row whose '
            '"$column" is not exactly any of the "$given" values it was '
            'given. The database treats them as equal, but the letter case, '
            'the padding or the column type differs. Store both columns with '
            'the same type and in the same form.',
      ));

  test('matches keys the driver returns in different types', () async {
    final driver = RecordingFakeDriver()
      ..enqueueRows([
        user(BigInt.from(1), 'ada'),
        user('2', 'bob'),
        user(Uint8List.fromList([3, 3]), 'cid'),
      ]);
    final posts = await load<Post>(
      driver,
      [
        post(1),
        post(BigInt.from(2)),
        post(Uint8List.fromList([3, 3])),
        post('1'),
      ],
      {'author'},
    );
    expect(
      [for (final post in posts) post.author?.name],
      ['ada', 'bob', 'cid', 'ada'],
    );
    expect(driver.queries.single.parameters, {
      'p0': 1,
      'p1': 2,
      'p2': [3, 3],
    });
    expect(posts[0].author, same(posts[3].author));
  });

  test('groups children by keys of another type', () async {
    final driver = RecordingFakeDriver()
      ..enqueueRows([post('1', id: 5), post('2', id: 6), post('1', id: 7)]);
    final users = await load<User>(
      driver,
      [user(1, 'ada'), user(BigInt.two, 'bob'), user(3, 'cid')],
      {'posts'},
    );
    expect(
      [
        for (final user in users) [for (final post in user.posts!) post.title],
      ],
      [
        ['post 5', 'post 7'],
        ['post 6'],
        <String>[],
      ],
    );
  });

  test('a text key finds an integer id on SQLite, and the reverse', () async {
    final driver = SqliteDriver.memory();
    await driver.open();
    addTearDown(driver.close);
    await driver.query('CREATE TABLE users (ID INTEGER PRIMARY KEY, NAME)');
    await driver.query(
      'CREATE TABLE posts (ID INTEGER PRIMARY KEY, TITLE TEXT, AUTHOR_ID TEXT)',
    );
    await driver.query("INSERT INTO users VALUES (1, 'ada'), (2, 'bob')");
    await driver.query("INSERT INTO posts VALUES (1, 'a', '2'), (2, 'b', '1')");

    final posts = await driver.query('SELECT * FROM posts ORDER BY id');
    expect(
      [
        for (final post in await load<Post>(driver, posts.rows, {'author'}))
          post.author?.name,
      ],
      ['bob', 'ada'],
    );
    final users = await driver.query('SELECT * FROM users ORDER BY id');
    expect(
      [
        for (final user in await load<User>(driver, users.rows, {'posts'}))
          user.posts?.single.title,
      ],
      ['b', 'a'],
    );
  });

  group('refuses a row SQLite matched by another form of the key', () {
    test('a parent, for a foreign key the database accepted', () async {
      const cases = [
        ('TEXT COLLATE NOCASE', "'ada'", 'TEXT', "'ADA'"),
        ('TEXT COLLATE RTRIM', "'US'", 'TEXT', "'US  '"),
        ('INTEGER', '7', 'TEXT', "'007'"),
      ];
      for (final (idType, id, keyType, key) in cases) {
        final driver = await linked(
          idType: idType,
          id: id,
          keyType: keyType,
          key: key,
        );
        final posts = await driver.query('SELECT * FROM posts');
        await expectLater(
          load<Post>(driver, posts.rows, {'author'}),
          refuses('Post.author', 'User', 'id', 'author_id'),
          reason: '$idType $id, $keyType $key',
        );
      }
    });

    test('a child, for an id in another letter case', () async {
      final driver = await linked(
        idType: 'TEXT COLLATE NOCASE',
        id: "'ada'",
        keyType: 'TEXT COLLATE NOCASE',
        key: "'ADA'",
      );
      final users = await driver.query('SELECT * FROM users');
      await expectLater(
        load<User>(driver, users.rows, {'posts'}),
        refuses('User.posts', 'Post', 'author_id', 'id'),
      );
    });
  });

  test('refuses another form of a key that an earlier batch held', () async {
    final driver = RecordingFakeDriver()
      ..enqueueRows([post('ada', id: 5)])
      ..enqueueRows([post('ada', id: 5)]);
    await expectLater(
      load<User>(
        driver,
        [
          user('ada', 'ada'),
          for (var id = 1; id < RelationLoader.batchSize; id++) user(id, '$id'),
          user('ADA', 'other'),
        ],
        {'posts'},
      ),
      refuses('User.posts', 'Post', 'author_id', 'id'),
    );
    expect(driver.queries, hasLength(2));
  });

  test('refuses the row before it loads the relations of that row', () async {
    final driver = RecordingFakeDriver()..enqueueRows([user('ada', 'ada')]);
    await expectLater(
      load<Post>(driver, [post('ADA')], {'author.posts'}),
      refuses('Post.author', 'User', 'id', 'author_id'),
    );
    expect(driver.queries, hasLength(1));
  });
}
