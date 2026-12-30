import 'package:ratel_orm/ratel_orm.dart';

import 'comment.dart';
import 'user.dart';

@Entity(table: 'posts')
final class Post {
  const Post({
    this.id,
    required this.title,
    required this.authorId,
    this.author,
    this.comments,
  });

  @Id()
  final int? id;
  final String title;
  final int authorId;
  @ManyToOne()
  final User? author;
  @OneToMany()
  final List<Comment>? comments;
}
