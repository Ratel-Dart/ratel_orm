import 'package:ratel_orm/ratel_orm.dart';

import 'comment.dart';

@Entity(table: 'notes')
final class Note {
  const Note({
    this.id,
    required this.body,
    required this.createdAt,
    this.pinned = false,
    this.comments,
  });

  @Id()
  final int? id;
  final String body;
  final DateTime createdAt;
  final bool pinned;
  @OneToMany()
  final List<Comment>? comments;
}
