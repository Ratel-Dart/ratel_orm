import 'package:ratel_orm/ratel_orm.dart';

import 'post.dart';
import 'user.dart';

@Entity(table: 'comments')
final class Comment {
  const Comment({
    this.id,
    required this.body,
    required this.postId,
    this.authorId,
    this.post,
    this.author,
  });

  @Id()
  final int? id;
  final String body;
  final int postId;
  final int? authorId;
  @ManyToOne()
  final Post? post;
  @ManyToOne()
  final User? author;
}
