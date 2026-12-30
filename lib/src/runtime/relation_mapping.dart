import 'entity_mapping.dart';
import 'relation_definition.dart';
import 'relation_kind.dart';

final class RelationMapping {
  const RelationMapping({
    required this.definition,
    required this.owner,
    required this.target,
  });

  final RelationDefinition definition;
  final EntityMapping owner;
  final EntityMapping target;

  String get field => definition.field;

  String get label => '${owner.entity}.$field';

  bool get isToMany => definition.kind == RelationKind.oneToMany;

  String get ownerField => isToMany ? owner.idField : definition.key;

  String get ownerColumn => owner.columnOf(ownerField);

  String get targetField => isToMany ? definition.key : target.idField;

  String get targetColumn => target.columnOf(targetField);
}
