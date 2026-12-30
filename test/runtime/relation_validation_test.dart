import 'package:ratel_orm/ratel_orm.dart';
import 'package:ratel_orm/runtime.dart';
import 'package:ratel_orm/src/runtime/entity_catalog.dart';
import 'package:ratel_orm/src/runtime/entity_mapping.dart';
import 'package:test/test.dart';

import '../support/blog_entities.dart';
import '../support/fixtures/definitions/comment_definition.dart';
import '../support/fixtures/definitions/post_definition.dart';
import '../support/fixtures/definitions/user_definition.dart';
import '../support/fixtures/definitions/widget_definition.dart';
import '../support/fixtures/entities/comment.dart';
import '../support/fixtures/entities/post.dart';
import '../support/fixtures/entities/user.dart';
import '../support/fixtures/entities/widget.dart';

void main() {
  EntityDefinition<Post> post(
    List<RelationDefinition> relations, {
    List<ColumnDefinition>? columns,
    Map<String, Object?> Function(Post post)? toRow,
  }) =>
      EntityDefinition<Post>(
        name: 'Post',
        columns: columns ?? PostDefinition.value.columns,
        relations: relations,
        fromRow: PostDefinition.value.fromRow,
        toRow: toRow ?? PostDefinition.value.toRow,
      );

  RelationDefinition author({String key = 'authorId', String? field}) =>
      RelationDefinition(
        kind: RelationKind.manyToOne,
        field: field ?? 'author',
        key: key,
        target: User,
      );

  RelationDefinition comments({String key = 'postId'}) => RelationDefinition(
        kind: RelationKind.oneToMany,
        field: 'comments',
        key: key,
        target: Comment,
      );

  void expectRefused(
    EntityDefinition<Post> definition,
    String message, {
    bool withUser = true,
  }) {
    final manifest = EntityManifest(entities: [
      definition,
      CommentDefinition.value,
      if (withUser) UserDefinition.value,
    ]);
    expect(
      () => RatelOrmRuntime.install(manifest),
      throwsA(isA<StateError>().having(
        (error) => error.message,
        'message',
        message,
      )),
    );
    expect(RatelOrmRuntime.installed, isNull);
  }

  test('an entity has no relations by default', () {
    expect(WidgetDefinition.value.relations, isEmpty);
    final catalog = EntityCatalog.of(
      const EntityManifest(entities: [WidgetDefinition.value]),
    );
    expect(catalog.relationsOf(catalog.lookup(Widget)!), isEmpty);
  });

  test('resolves the relations of every entity', () {
    final catalog = EntityCatalog.of(BlogEntities.manifest);
    expect(
      {
        for (final entity in catalog.entities)
          entity.entity: [...catalog.relationsOf(entity).keys],
      },
      {
        'User': ['posts'],
        'Post': ['author', 'comments'],
        'Comment': ['post', 'author'],
        'Category': ['parent', 'children'],
      },
    );
  });

  test('refuses a target that is not in the manifest', () {
    expectRefused(
      post([author()]),
      'The relation Post.author points to User, which is not in the Ratel ORM '
      'entity manifest: annotate it with @Entity() and give it an @Id() '
      'field.',
      withUser: false,
    );
  });

  test('refuses a many-to-one key that is not a column of the entity', () {
    expectRefused(
      post([author(key: 'writerId')]),
      'The relation Post.author needs its foreign key in the field "writerId" '
      'of Post, which has no such column: add the field, or name the one that '
      'holds the key with @ManyToOne(field: ...).',
    );
  });

  test('refuses a one-to-many key that is not a column of the target', () {
    expectRefused(
      post([comments(key: 'articleId')]),
      'The relation Post.comments needs its foreign key in the field '
      '"articleId" of Comment, which has no such column: add the field, or '
      'name the one that holds the key with @OneToMany(mappedBy: ...).',
    );
  });

  test('refuses a relation with the name of a column field', () {
    expectRefused(
      post([author(field: 'title')]),
      'The entity Post declares the field "title" both as a column and as a '
      'relation: keep the foreign key in a field of its own, such as '
      '"titleId".',
    );
  });

  test('refuses a relation declared twice or without a name', () {
    expectRefused(
      post([author(), author()]),
      'The entity Post declares the relation "author" twice.',
    );
    expectRefused(
      post([author(field: '')]),
      'The entity Post has a relation with an empty field name.',
    );
  });

  test('accepts a key column that is named like the relation', () {
    final mapping = EntityMapping.of(post(
      [author()],
      columns: const [
        ColumnDefinition(field: 'id', isId: true),
        ColumnDefinition(field: 'title'),
        ColumnDefinition(field: 'authorId', name: 'author'),
      ],
    ));
    expect(mapping.columnOf('authorId'), 'author');
    expect(mapping.relations.keys, ['author']);
  });

  test('refuses a toRow that returns a relation field', () {
    final mapping = EntityMapping.of(post(
      [author()],
      toRow: (post) => {
        'id': post.id,
        'title': post.title,
        'authorId': post.authorId,
        'author': post.author,
      },
    ));
    expect(
      () => mapping.columnValuesOf(const Post(title: 'a', authorId: 1)),
      throwsA(isA<MappingException>().having(
        (error) => error.message,
        'message',
        allOf(contains('Post.toRow'), contains('"author"')),
      )),
    );
  });
}
