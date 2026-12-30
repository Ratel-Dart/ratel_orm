import 'package:ratel_orm/ratel_orm.dart';

import '../entities/post.dart';

final class PostRepository extends RatelRepository<Post, int> {
  PostRepository(super.driver);
}
