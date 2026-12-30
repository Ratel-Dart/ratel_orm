import 'relation_kind.dart';

final class RelationDefinition {
  const RelationDefinition({
    required this.kind,
    required this.field,
    required this.key,
    required this.target,
  });

  final RelationKind kind;
  final String field;
  final String key;
  final Type target;
}
