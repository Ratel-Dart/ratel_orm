import 'package:ratel_orm/ratel_orm.dart';
import 'package:ratel_orm/runtime.dart';
import 'package:test/test.dart';

import '../support/fixtures/definitions/category_definition.dart';
import '../support/fixtures/definitions/post_definition.dart';
import '../support/fixtures/entities/category.dart';
import '../support/fixtures/entities/comment.dart';
import '../support/fixtures/entities/user.dart';

void main() {
  const ada = User(id: 1, name: 'ada');
  const comment = Comment(id: 2, body: 'hi', postId: 3);

  EntityRow row([Map<String, Object?> relations = const {}]) =>
      EntityRow(PostDefinition.value, const {}, relations: relations);

  EntityRow category([Map<String, Object?> relations = const {}]) =>
      EntityRow(CategoryDefinition.value, const {}, relations: relations);

  Matcher mappingError(String message) =>
      throwsA(isA<MappingException>().having(
        (error) => error.message,
        'message',
        message,
      ));

  test('reads a loaded entity, and null when absent or not loaded', () {
    expect(row({'author': ada}).entityOrNull<User>('author'), same(ada));
    expect(row({'author': null}).entityOrNull<User>('author'), isNull);
    expect(row().entityOrNull<User>('author'), isNull);
  });

  test('a nullable list tells not loaded from loaded without rows', () {
    expect(row().entitiesOrNull<Comment>('comments'), isNull);
    expect(
      row({'comments': <Object>[]}).entitiesOrNull<Comment>('comments'),
      isEmpty,
    );
    expect(
      row({
        'comments': <Object>[comment],
      }).entitiesOrNull<Comment>('comments'),
      [same(comment)],
    );
  });

  test('a required list is empty when not loaded', () {
    const leaf = Category(code: 'leaf');
    expect(category().entities<Category>('children'), isEmpty);
    expect(
      category({'children': <Object>[]}).entities<Category>('children'),
      isEmpty,
    );
    expect(
      category({
        'children': <Object>[leaf],
      }).entities<Category>('children'),
      [same(leaf)],
    );
  });

  test('lists are typed and cannot be modified', () {
    final loaded = row({
      'comments': <Object>[comment],
    }).entities<Comment>('comments');
    expect(loaded, isA<List<Comment>>());
    expect(() => loaded.add(comment), throwsUnsupportedError);
    final unloaded = row().entities<Comment>('comments');
    expect(unloaded, isA<List<Comment>>());
    expect(() => unloaded.add(comment), throwsUnsupportedError);
  });

  test('refuses a field that is not a relation of that kind', () {
    expect(
      () => row().entityOrNull<User>('title'),
      mappingError('The entity Post has no manyToOne relation "title".'),
    );
    expect(
      () => row().entityOrNull<Comment>('comments'),
      mappingError('The entity Post has no manyToOne relation "comments".'),
    );
    expect(
      () => row().entities<User>('author'),
      mappingError('The entity Post has no oneToMany relation "author".'),
    );
  });

  test('refuses a related entity of another type', () {
    expect(
      () => row({'author': comment}).entityOrNull<User>('author'),
      mappingError(
        'Cannot map Post.author: expected User, but the relation loaded '
        'Comment.',
      ),
    );
    expect(
      () => row({
        'comments': <Object>[ada],
      }).entitiesOrNull<Comment>('comments'),
      mappingError(
        'Cannot map Post.comments: expected Comment, but the relation loaded '
        'User.',
      ),
    );
  });
}
