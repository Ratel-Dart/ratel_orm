import 'package:ratel_orm/runtime.dart';

import '../entities/comment.dart';
import '../entities/post.dart';
import '../entities/user.dart';

abstract final class CommentDefinition {
  static const value = EntityDefinition<Comment>(
    name: 'Comment',
    table: 'comments',
    columns: [
      ColumnDefinition(field: 'id', isId: true),
      ColumnDefinition(field: 'body'),
      ColumnDefinition(field: 'postId'),
      ColumnDefinition(field: 'authorId'),
    ],
    relations: [
      RelationDefinition(
        kind: RelationKind.manyToOne,
        field: 'post',
        key: 'postId',
        target: Post,
      ),
      RelationDefinition(
        kind: RelationKind.manyToOne,
        field: 'author',
        key: 'authorId',
        target: User,
      ),
    ],
    fromRow: _fromRow,
    toRow: _toRow,
  );

  static Comment _fromRow(EntityRow row) => Comment(
        id: row.integerOrNull('id'),
        body: row.text('body'),
        postId: row.integer('postId'),
        authorId: row.integerOrNull('authorId'),
        post: row.entityOrNull<Post>('post'),
        author: row.entityOrNull<User>('author'),
      );

  static Map<String, Object?> _toRow(Comment comment) => {
        'id': comment.id,
        'body': comment.body,
        'postId': comment.postId,
        'authorId': comment.authorId,
      };
}
