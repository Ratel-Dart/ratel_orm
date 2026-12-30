import 'package:ratel_orm/src/repository/include_tree.dart';
import 'package:ratel_orm/src/runtime/entity_catalog.dart';
import 'package:test/test.dart';

import '../support/blog_entities.dart';
import '../support/fixtures/entities/post.dart';
import '../support/fixtures/entities/widget.dart';
import '../support/test_entities.dart';

void main() {
  final catalog = EntityCatalog.of(BlogEntities.manifest);

  IncludeTree tree(Set<String> paths) =>
      IncludeTree.of(catalog, catalog.lookup(Post)!, paths);

  Map<String, Object?> shape(IncludeTree tree) => {
        for (final MapEntry(key: relation, value: nested) in tree.branches)
          relation.label: shape(nested),
      };

  Matcher refused(String message) => throwsA(isA<ArgumentError>()
      .having((error) => error.message, 'message', message));

  test('is empty without paths', () {
    expect(tree({}).branches, isEmpty);
  });

  test('merges paths that share a prefix, in the order given', () {
    expect(
      shape(tree({'comments.author', 'author', 'comments', 'comments.post'})),
      {
        'Post.comments': {
          'Comment.author': <String, Object?>{},
          'Comment.post': <String, Object?>{},
        },
        'Post.author': <String, Object?>{},
      },
    );
  });

  test('follows a cycle as deep as the path', () {
    expect(shape(tree({'author.posts.author'})), {
      'Post.author': {
        'User.posts': {'Post.author': <String, Object?>{}},
      },
    });
  });

  test('refuses an unknown relation and lists the known ones', () {
    expect(
      () => tree({'autor'}),
      refused(
        'Cannot include "autor": Post has no relation "autor". The relations '
        'of Post are "author", "comments".',
      ),
    );
    expect(
      () => tree({'comments.writer.posts'}),
      refused(
        'Cannot include "comments.writer.posts": Comment has no relation '
        '"writer". The relations of Comment are "post", "author".',
      ),
    );
    expect(() => tree({'authorId'}), throwsArgumentError);
    expect(() => tree({'author.'}), throwsArgumentError);
    expect(() => tree({''}), throwsArgumentError);
  });

  test('says how to add a relation when the entity has none', () {
    final widgets = EntityCatalog.of(TestEntities.manifest);
    expect(
      () => IncludeTree.of(widgets, widgets.lookup(Widget)!, {'parts'}),
      refused(
        'Cannot include "parts": Widget has no relation "parts". Widget has '
        'no relations: mark a field with @ManyToOne() or @OneToMany() to add '
        'one.',
      ),
    );
  });

  test('requires the selected columns to hold the keys of its relations', () {
    final include = tree({'author.posts', 'comments'});
    include.requireColumns([]);
    include.requireColumns(['id', 'author_id']);
    include.requireColumns(['ID', 'AUTHOR_ID']);
    expect(
      () => include.requireColumns(['id', 'title']),
      refused(
        'Cannot include Post.author: the query selects only "id", "title", '
        'without "author_id", which links the relation. Add "author_id" to '
        'select(), or leave select() out to read every column.',
      ),
    );
    expect(() => include.requireColumns(['author_id']), throwsArgumentError);
    tree({}).requireColumns(['title']);
  });
}
