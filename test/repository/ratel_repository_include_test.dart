import 'package:ratel_orm/ratel_orm.dart';
import 'package:test/test.dart';

import '../support/blog_entities.dart';
import '../support/fixtures/entities/post.dart';
import '../support/fixtures/entities/user.dart';
import '../support/fixtures/repositories/category_repository.dart';
import '../support/fixtures/repositories/post_repository.dart';
import '../support/fixtures/repositories/user_repository.dart';
import '../support/recording_fake_driver.dart';

void main() {
  BlogEntities.install();

  const selectPosts = 'SELECT "id", "title", "author_id" FROM "posts"';
  const selectUsers = 'SELECT "id", "name" FROM "users"';
  const selectComments =
      'SELECT "id", "body", "post_id", "author_id" FROM "comments"';

  late RecordingFakeDriver driver;
  late PostRepository posts;

  Map<String, Object?> post(int id, int? authorId) =>
      {'id': id, 'title': 'post $id', 'author_id': authorId};

  Map<String, Object?> user(int id) => {'id': id, 'name': 'user $id'};

  Map<String, Object?> comment(int id, int postId, [int? authorId]) => {
        'id': id,
        'body': 'comment $id',
        'post_id': postId,
        'author_id': authorId,
      };

  setUp(() {
    driver = RecordingFakeDriver();
    posts = PostRepository(driver);
  });

  test('runs no relation query unless asked', () async {
    driver.enqueueRows([post(1, 7), post(2, 8)]);
    final found = await posts.findAll();
    expect(driver.statements, [selectPosts]);
    expect(found.first.author, isNull);
    expect(found.first.comments, isNull);
  });

  test('loads a many-to-one with one query over the distinct keys', () async {
    driver
      ..enqueueRows([post(1, 7), post(2, 8), post(3, 7), post(4, 9)])
      ..enqueueRows([user(8), user(7)]);
    final found = await posts.findAll(include: {'author'});
    expect(driver.statements, [
      selectPosts,
      '$selectUsers WHERE "id" IN (@p0, @p1, @p2)',
    ]);
    expect(driver.lastParameters, {'p0': 7, 'p1': 8, 'p2': 9});
    expect(
      [for (final post in found) post.author?.name],
      ['user 7', 'user 8', 'user 7', null],
    );
    expect(found[0].author, same(found[2].author));
    expect(found[0].comments, isNull);
  });

  test('loads a one-to-many with one query ordered by the child id', () async {
    driver
      ..enqueueRows([post(1, 7), post(2, 8)])
      ..enqueueRows([comment(4, 1), comment(5, 1)]);
    final found = await posts.findAll(include: {'comments'});
    expect(driver.statements, [
      selectPosts,
      '$selectComments WHERE "post_id" IN (@p0, @p1) ORDER BY "id" ASC',
    ]);
    expect(driver.lastParameters, {'p0': 1, 'p1': 2});
    expect([for (final comment in found[0].comments!) comment.id], [4, 5]);
    expect(found[1].comments, isEmpty);
    expect(found[0].author, isNull);
  });

  test('runs one query per relation of a nested path, depth first', () async {
    driver
      ..enqueueRows([post(1, 7), post(2, 7)])
      ..enqueueRows([comment(4, 1, 8), comment(5, 1), comment(6, 2, 7)])
      ..enqueueRows([user(7), user(8)])
      ..enqueueRows([user(7)]);
    final found = await posts.findAll(include: {'comments.author', 'author'});
    expect(driver.statements, [
      selectPosts,
      '$selectComments WHERE "post_id" IN (@p0, @p1) ORDER BY "id" ASC',
      '$selectUsers WHERE "id" IN (@p0, @p1)',
      '$selectUsers WHERE "id" IN (@p0)',
    ]);
    expect(driver.queries[2].parameters, {'p0': 8, 'p1': 7});
    expect(
      [for (final comment in found[0].comments!) comment.author?.name],
      ['user 8', null],
    );
    expect(found[1].comments!.single.author?.name, 'user 7');
    expect(found[0].author?.name, 'user 7');
  });

  test('follows a cycle only as deep as the path', () async {
    driver
      ..enqueueRows([post(1, 7)])
      ..enqueueRows([user(7)])
      ..enqueueRows([post(1, 7), post(2, 7)])
      ..enqueueRows([user(7)]);
    final found = await posts.findById(1, include: {'author.posts.author'});
    expect(driver.queries, hasLength(4));
    final siblings = found!.author!.posts!;
    expect(siblings, hasLength(2));
    expect(siblings[0].author, same(siblings[1].author));
    expect(siblings[0].author?.posts, isNull);
  });

  test('skips the query when no row has a key', () async {
    final categories = CategoryRepository(driver);
    driver.enqueueRows([
      {'code': 'root', 'parent_code': null},
    ]);
    final found = await categories.findAll(include: {'parent.children'});
    expect(driver.queries, hasLength(1));
    expect(found.single.parent, isNull);
    expect(found.single.children, isEmpty);

    expect(await posts.findAll(include: {'author', 'comments'}), isEmpty);
    expect(await posts.findById(1, include: {'author'}), isNull);
    expect(driver.queries, hasLength(3));
  });

  test('splits the keys into batches a driver accepts', () async {
    const total = 2000;
    driver
      ..enqueueRows([for (var id = 1; id <= total; id++) post(id, id)])
      ..enqueueRows([for (var id = 1; id <= 999; id++) user(id)])
      ..enqueueRows([for (var id = 1000; id <= 1998; id++) user(id)])
      ..enqueueRows([user(1999), user(2000)]);
    final found = await posts.findAll(include: {'author.posts'});
    expect(
      [for (final query in driver.queries) query.parameters.length],
      [0, 999, 999, 2, 999, 999, 2],
    );
    expect(driver.queries[2].parameters['p0'], 1000);
    expect(found, hasLength(total));
    expect(found.every((post) => post.author?.id == post.id), isTrue);
  });

  test('find loads relations of the rows a query matches', () async {
    driver
      ..enqueueRows([post(3, 7)])
      ..enqueueRows([user(7)]);
    final found = await posts.find(
      Query.from('posts').select(['id', 'title', 'author_id']).limit(1),
      include: {'author'},
    );
    expect(driver.statements, [
      '$selectPosts LIMIT 1',
      '$selectUsers WHERE "id" IN (@p0)',
    ]);
    expect(found.single.author?.name, 'user 7');
  });

  test('find refuses a selection without the key before any query', () async {
    await expectLater(
      UserRepository(driver).find(
        Query.from('users').select(['name']),
        include: {'posts'},
      ),
      throwsA(isA<ArgumentError>().having(
        (error) => error.message,
        'message',
        'Cannot include User.posts: the query selects only "name", without '
            '"id", which links the relation. Add "id" to select(), or leave '
            'select() out to read every column.',
      )),
    );
    expect(driver.queries, isEmpty);
  });

  test('find refuses rows that come back without the key', () async {
    driver.enqueueRows([
      {'name': 'ada'},
    ]);
    await expectLater(
      UserRepository(driver).find(
        Query.from('user_names'),
        include: {'posts'},
      ),
      throwsA(isA<MappingException>().having(
        (error) => error.message,
        'message',
        allOf(contains('User.posts'), contains('no column "id"')),
      )),
    );
    expect(driver.queries, hasLength(1));
  });

  test('an unknown path fails before any query', () async {
    final refused = throwsA(isA<ArgumentError>().having(
      (error) => error.message,
      'message',
      allOf(contains('Post has no relation "autor"'),
          contains('"author", "comments"')),
    ));
    await expectLater(posts.findAll(include: {'autor'}), refused);
    await expectLater(posts.findById(1, include: {'autor'}), refused);
    await expectLater(
      posts.find(Query.from('posts'), include: {'autor'}),
      refused,
    );
    expect(driver.queries, isEmpty);
  });

  test('a failing relation query propagates untouched', () async {
    final error = QueryExecutionException('boom', sql: 'x');
    driver.enqueueRows([post(1, 7)]);
    final failing = posts.findAll(include: {'author'});
    driver.errorToThrow = error;
    await expectLater(failing, throwsA(same(error)));
    expect(driver.queries, hasLength(2));
  });

  test('insert and update write no relation field and load none', () async {
    const edited = Post(
      id: 1,
      title: 'post 1',
      authorId: 7,
      author: User(id: 7, name: 'ada'),
      comments: [],
    );
    driver
      ..enqueueRows([post(1, 7)])
      ..enqueueRows([post(1, 7)]);
    final inserted = await posts.insert(edited);
    final updated = await posts.update(edited);
    expect(driver.statements, [
      'INSERT INTO "posts" ("id", "title", "author_id") '
          'VALUES (@c0, @c1, @c2) RETURNING "id", "title", "author_id"',
      'UPDATE "posts" SET "title" = @c0, "author_id" = @c1 WHERE "id" = @id '
          'RETURNING "id", "title", "author_id"',
    ]);
    for (final stored in [inserted, updated!]) {
      expect(stored.author, isNull);
      expect(stored.comments, isNull);
    }
  });
}
