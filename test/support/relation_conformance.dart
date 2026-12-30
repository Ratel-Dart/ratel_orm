import 'package:ratel_orm/ratel_orm.dart';
import 'package:test/test.dart';

import 'fixtures/entities/category.dart';
import 'fixtures/entities/comment.dart';
import 'fixtures/entities/post.dart';
import 'fixtures/entities/user.dart';
import 'fixtures/repositories/category_repository.dart';
import 'fixtures/repositories/comment_repository.dart';
import 'fixtures/repositories/post_repository.dart';
import 'fixtures/repositories/user_repository.dart';

abstract final class RelationConformance {
  static const _root = '00000000-0000-4000-8000-000000000001';
  static const _left = '00000000-0000-4000-8000-000000000002';
  static const _right = '00000000-0000-4000-8000-000000000003';

  static const _tables = ['comments', 'posts', 'users', 'categories'];

  static void run(
    RatelDriver Function() create, {
    required String idType,
    required String codeType,
  }) {
    group('relations', () {
      late RatelDriver driver;
      late UserRepository users;
      late PostRepository posts;
      late CommentRepository comments;
      late CategoryRepository categories;

      Future<void> dropTables() async {
        for (final table in _tables) {
          await driver.query('DROP TABLE IF EXISTS $table');
        }
      }

      setUp(() async {
        driver = create();
        await driver.open();
        await dropTables();
        await driver.query(
          'CREATE TABLE users (id $idType, name text NOT NULL)',
        );
        await driver.query(
          'CREATE TABLE posts (id $idType, title text NOT NULL, '
          'author_id bigint NOT NULL)',
        );
        await driver.query(
          'CREATE TABLE comments (id $idType, body text NOT NULL, '
          'post_id bigint NOT NULL, author_id bigint)',
        );
        await driver.query(
          'CREATE TABLE categories (code $codeType PRIMARY KEY, '
          'parent_code $codeType)',
        );
        users = UserRepository(driver);
        posts = PostRepository(driver);
        comments = CommentRepository(driver);
        categories = CategoryRepository(driver);
      });

      tearDown(() async {
        await dropTables();
        await driver.close();
      });

      Future<void> seed() async {
        await users.insert(const User(id: 1, name: 'ada'));
        await users.insert(const User(id: 2, name: 'bob'));
        await posts.insert(const Post(id: 10, title: 'first', authorId: 1));
        await posts.insert(const Post(id: 11, title: 'second', authorId: 1));
        await posts.insert(const Post(id: 12, title: 'third', authorId: 2));
        await comments.insert(
          const Comment(id: 102, body: 'late', postId: 10, authorId: 1),
        );
        await comments.insert(
          const Comment(id: 101, body: 'anonymous', postId: 10),
        );
        await comments.insert(
          const Comment(id: 100, body: 'early', postId: 10, authorId: 2),
        );
        await comments.insert(
          const Comment(id: 103, body: 'other', postId: 12, authorId: 2),
        );
      }

      test('loads nothing unless asked', () async {
        await seed();
        for (final post in await posts.findAll()) {
          expect(post.author, isNull);
          expect(post.comments, isNull);
        }
        expect((await posts.findById(10))?.comments, isNull);
        expect((await posts.find(Query.from('posts'))).first.author, isNull);
      });

      test('loads parents, ordered children and nested relations', () async {
        await seed();
        final found = await posts.find(
          Query.from('posts').orderBy('id'),
          include: {'author', 'comments.author'},
        );
        expect(
          [for (final post in found) post.author?.name],
          ['ada', 'ada', 'bob'],
        );
        expect(found[0].author, same(found[1].author));
        expect(
          [
            for (final post in found)
              [for (final comment in post.comments!) comment.body],
          ],
          [
            ['early', 'anonymous', 'late'],
            <String>[],
            ['other'],
          ],
        );
        expect(
          [for (final comment in found.first.comments!) comment.author?.name],
          ['bob', null, 'ada'],
        );
        expect(found.first.comments!.first.post, isNull);
      });

      test('findById loads the relations of one row', () async {
        await seed();
        final post = await posts.findById(10, include: {'author', 'comments'});
        expect(post?.author?.name, 'ada');
        expect(post?.comments, hasLength(3));
        expect(await posts.findById(99, include: {'author'}), isNull);
      });

      test('a cycle goes as deep as the path says', () async {
        await seed();
        final post = await posts.findById(10, include: {'author.posts.author'});
        final siblings = post!.author!.posts!;
        expect([for (final sibling in siblings) sibling.id], [10, 11]);
        expect(siblings.first.author?.name, 'ada');
        expect(siblings.first.author?.posts, isNull);
        expect(siblings.first.comments, isNull);
      });

      test('text ids relate rows of one table to each other', () async {
        await categories.insert(const Category(code: _root));
        await categories.insert(
          const Category(code: _right, parentCode: _root),
        );
        await categories.insert(const Category(code: _left, parentCode: _root));

        final root = await categories.findById(_root, include: {'children'});
        expect([
          for (final child in root!.children) child.code
        ], [
          _left,
          _right,
        ]);
        final left = await categories.findById(_left, include: {'parent'});
        expect(left?.parent?.code, _root);
        expect(left?.children, isEmpty);
      });

      test('loads more parents than one batch of keys holds', () async {
        const total = 1200;
        await driver.transaction((session) async {
          for (var id = 1; id <= total; id++) {
            await users.insert(User(id: id, name: 'user $id'));
            await posts.insert(Post(id: id, title: 'post', authorId: id));
          }
        });
        final found = await posts.findAll(include: {'author.posts'});
        expect(found, hasLength(total));
        for (final post in found) {
          expect(post.author?.id, post.authorId);
          expect(post.author?.posts?.single.id, post.id);
        }
      });

      test('relation queries join the open transaction', () async {
        await expectLater(
          driver.transaction<void>((session) async {
            await seed();
            final post =
                await posts.findById(10, include: {'author', 'comments'});
            expect(post?.author?.name, 'ada');
            expect(post?.comments, hasLength(3));
            throw StateError('undo');
          }).timeout(const Duration(seconds: 10)),
          throwsA(
            isA<StateError>()
                .having((error) => error.message, 'message', 'undo'),
          ),
        );
        expect(await users.findAll(), isEmpty);
      });

      test('insert and update ignore relation fields', () async {
        await seed();
        final stored = await posts.insert(
          const Post(
            title: 'fourth',
            authorId: 1,
            author: User(id: 7, name: 'ignored'),
            comments: [Comment(id: 900, body: 'ignored', postId: 1)],
          ),
        );
        expect(stored.id, isNotNull);
        expect(stored.author, isNull);
        expect(stored.comments, isNull);

        final loaded = await posts.findById(10, include: {'comments'});
        final updated = await posts.update(
          Post(
            id: 10,
            title: 'edited',
            authorId: 2,
            comments: loaded!.comments,
          ),
        );
        expect(updated?.title, 'edited');
        expect(updated?.comments, isNull);
        expect(await users.findAll(), hasLength(2));
        expect(await comments.findAll(), hasLength(4));
      });

      test('whereIn matches the listed values and nothing for none', () async {
        await seed();
        Future<List<int?>> ids(Query query) async => [
              for (final post in await posts.find(query.orderBy('id'))) post.id,
            ];

        expect(
          await ids(Query.from('posts').whereIn('id', [10, 12, 99])),
          [10, 12],
        );
        expect(
          await ids(Query.from('posts').whereIn('title', ['second', null])),
          [11],
        );
        expect(await ids(Query.from('posts').whereIn('id', [])), isEmpty);
        expect(
          await ids(
            Query.from('posts').where('author_id', '=', 1).whereIn('id', []),
          ),
          isEmpty,
        );
        expect(
          await ids(
            Query.from('posts').whereIn('id', []).orWhereIn('id', [11]),
          ),
          [11],
        );
      });
    });
  }
}
