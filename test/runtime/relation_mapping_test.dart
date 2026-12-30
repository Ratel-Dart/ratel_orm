import 'package:ratel_orm/src/runtime/entity_catalog.dart';
import 'package:ratel_orm/src/runtime/relation_mapping.dart';
import 'package:test/test.dart';

import '../support/blog_entities.dart';
import '../support/fixtures/entities/category.dart';
import '../support/fixtures/entities/post.dart';

void main() {
  final catalog = EntityCatalog.of(BlogEntities.manifest);

  RelationMapping relation(Type owner, String field) =>
      catalog.relationsOf(catalog.lookup(owner)!)[field]!;

  test('a many-to-one links its key field to the id of the target', () {
    final author = relation(Post, 'author');
    expect(author.label, 'Post.author');
    expect(author.isToMany, isFalse);
    expect(author.target.entity, 'User');
    expect(author.ownerField, 'authorId');
    expect(author.ownerColumn, 'author_id');
    expect(author.targetField, 'id');
    expect(author.targetColumn, 'id');
  });

  test('a one-to-many links its id to the key field of the target', () {
    final comments = relation(Post, 'comments');
    expect(comments.isToMany, isTrue);
    expect(comments.target.entity, 'Comment');
    expect(comments.ownerColumn, 'id');
    expect(comments.targetField, 'postId');
    expect(comments.targetColumn, 'post_id');
  });

  test('an entity can relate to itself both ways', () {
    final parent = relation(Category, 'parent');
    final children = relation(Category, 'children');
    expect(parent.target, same(parent.owner));
    expect(parent.ownerColumn, 'parent_code');
    expect(parent.targetColumn, 'code');
    expect(children.ownerColumn, 'code');
    expect(children.targetColumn, 'parent_code');
  });
}
