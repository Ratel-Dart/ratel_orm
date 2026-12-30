import 'package:ratel_orm/ratel_orm.dart';

import 'post.dart';

@Entity(table: 'users')
final class User {
  const User({this.id, required this.name, this.posts});

  @Id()
  final int? id;
  final String name;
  @OneToMany(mappedBy: 'authorId')
  final List<Post>? posts;
}
