import 'entity_manifest.dart';
import 'entity_mapping.dart';
import 'relation_definition.dart';
import 'relation_kind.dart';
import 'relation_mapping.dart';

final class EntityCatalog {
  EntityCatalog._(this.manifest, this._byType, this._relations);

  static final Expando<EntityCatalog> _catalogs = Expando('EntityCatalog');

  static EntityCatalog of(EntityManifest manifest) =>
      _catalogs[manifest] ??= _build(manifest);

  final EntityManifest manifest;
  final Map<Type, EntityMapping> _byType;
  final Map<Type, Map<String, RelationMapping>> _relations;

  Iterable<EntityMapping> get entities => _byType.values;

  EntityMapping? lookup(Type type) => _byType[type];

  Map<String, RelationMapping> relationsOf(EntityMapping entity) =>
      _relations[entity.type] ?? const {};

  static EntityCatalog _build(EntityManifest manifest) {
    final byType = <Type, EntityMapping>{};
    for (final definition in manifest.entities) {
      final mapping = EntityMapping.of(definition);
      final previous = byType[mapping.type];
      if (previous != null) {
        throw StateError(
          'The entity type ${mapping.type} is listed twice in the Ratel ORM '
          'entity manifest, as ${previous.entity} and ${mapping.entity}.',
        );
      }
      byType[mapping.type] = mapping;
    }
    return EntityCatalog._(manifest, Map.unmodifiable(byType), {
      for (final entity in byType.values)
        entity.type: Map.unmodifiable({
          for (final relation in entity.relations.values)
            relation.field: _relation(entity, relation, byType),
        }),
    });
  }

  static RelationMapping _relation(
    EntityMapping owner,
    RelationDefinition definition,
    Map<Type, EntityMapping> byType,
  ) {
    final label = '${owner.entity}.${definition.field}';
    final target = byType[definition.target];
    if (target == null) {
      throw StateError(
        'The relation $label points to ${definition.target}, which is not in '
        'the Ratel ORM entity manifest: annotate it with @Entity() and give '
        'it an @Id() field.',
      );
    }
    final key = definition.key;
    final (holder, annotation) = switch (definition.kind) {
      RelationKind.manyToOne => (owner, '@ManyToOne(field: ...)'),
      RelationKind.oneToMany => (target, '@OneToMany(mappedBy: ...)'),
    };
    if (!holder.hasColumnFor(key)) {
      throw StateError(
        'The relation $label needs its foreign key in the field "$key" of '
        '${holder.entity}, which has no such column: add the field, or name '
        'the one that holds the key with $annotation.',
      );
    }
    return RelationMapping(
      definition: definition,
      owner: owner,
      target: target,
    );
  }
}
