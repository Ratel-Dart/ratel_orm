import 'package:ratel_orm/ratel_orm.dart';

import 'note.dart';

@Entity(table: 'comments')
final class Comment {
  const Comment({
    this.id,
    required this.noteId,
    required this.body,
    this.note,
  });

  @Id()
  final int? id;
  final int noteId;
  final String body;
  @ManyToOne()
  final Note? note;
}
