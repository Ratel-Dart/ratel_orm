import '../runtime/entity_catalog.dart';
import '../runtime/entity_mapping.dart';
import '../runtime/relation_mapping.dart';

final class IncludeTree {
  IncludeTree._();

  factory IncludeTree.of(
    EntityCatalog catalog,
    EntityMapping entity,
    Set<String> paths,
  ) {
    final root = IncludeTree._();
    for (final path in paths) {
      var node = root;
      var current = entity;
      for (final name in path.split('.')) {
        final relations = catalog.relationsOf(current);
        final relation = relations[name];
        if (relation == null) {
          throw ArgumentError(
            _unknown(path, name, current.entity, relations.keys),
            'include',
          );
        }
        node = node._branches.putIfAbsent(relation, IncludeTree._);
        current = relation.target;
      }
    }
    return root;
  }

  final Map<RelationMapping, IncludeTree> _branches = {};

  Iterable<MapEntry<RelationMapping, IncludeTree>> get branches =>
      _branches.entries;

  void requireColumns(List<String> selected) {
    if (selected.isEmpty) return;
    final names = {for (final column in selected) column.toLowerCase()};
    for (final relation in _branches.keys) {
      final column = relation.ownerColumn;
      if (names.contains(column.toLowerCase())) continue;
      throw ArgumentError(
        'Cannot include ${relation.label}: the query selects only '
            '${_quoted(selected)}, without "$column", which links the '
            'relation. Add "$column" to select(), or leave select() out to '
            'read every column.',
        'query',
      );
    }
  }

  static String _unknown(
    String path,
    String name,
    String entity,
    Iterable<String> relations,
  ) {
    final known = relations.isEmpty
        ? '$entity has no relations: mark a field with @ManyToOne() or '
            '@OneToMany() to add one.'
        : 'The relations of $entity are ${_quoted(relations)}.';
    return 'Cannot include "$path": $entity has no relation "$name". $known';
  }

  static String _quoted(Iterable<String> names) =>
      names.map((name) => '"$name"').join(', ');
}
