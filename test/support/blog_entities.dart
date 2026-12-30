import 'package:ratel_orm/runtime.dart';

import 'fixtures/definitions/category_definition.dart';
import 'fixtures/definitions/comment_definition.dart';
import 'fixtures/definitions/post_definition.dart';
import 'fixtures/definitions/user_definition.dart';

abstract final class BlogEntities {
  static const manifest = EntityManifest(
    entities: [
      UserDefinition.value,
      PostDefinition.value,
      CommentDefinition.value,
      CategoryDefinition.value,
    ],
  );

  static void install() => RatelOrmRuntime.install(manifest);
}
