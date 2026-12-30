import 'package:ratel_orm/ratel_orm.dart';

import '../entities/comment.dart';

final class CommentRepository extends RatelRepository<Comment, int> {
  CommentRepository(super.driver);
}
