import '../driver/ratel_driver.dart';
import '../exceptions/mapping_exception.dart';
import '../query/query.dart';
import '../runtime/entity_mapping.dart';
import '../runtime/relation_mapping.dart';
import 'include_tree.dart';
import 'relation_key.dart';
import 'row_mapper.dart';

final class RelationLoader {
  const RelationLoader(this._driver);

  static const int batchSize = 999;

  final RatelDriver _driver;

  Future<List<Object>> load(
    EntityMapping entity,
    List<Map<String, Object?>> rows,
    IncludeTree include,
  ) async {
    final related = [for (final _ in rows) <String, Object?>{}];
    for (final MapEntry(key: relation, value: nested) in include.branches) {
      final keys = [
        for (final row in rows)
          RelationKey.read(
            entity,
            relation.ownerField,
            row,
            relation: relation.label,
          ),
      ];
      final targets = await _targets(relation, keys, nested);
      for (var i = 0; i < rows.length; i++) {
        final found = targets[keys[i]] ?? const [];
        related[i][relation.field] =
            relation.isToMany ? found : found.firstOrNull;
      }
    }
    return [
      for (var i = 0; i < rows.length; i++)
        RowMapper.map(entity, rows[i], relations: related[i]),
    ];
  }

  Future<Map<RelationKey, List<Object>>> _targets(
    RelationMapping relation,
    List<RelationKey?> keys,
    IncludeTree nested,
  ) async {
    final requested = keys.nonNulls.toSet().toList();
    final matched = <RelationKey>[];
    final rows = <Map<String, Object?>>[];
    for (var start = 0; start < requested.length; start += batchSize) {
      final batch = requested.skip(start).take(batchSize).toSet();
      for (final row in await _rows(relation, batch)) {
        matched.add(_keyOf(relation, row, batch));
        rows.add(row);
      }
    }
    final entities = await load(relation.target, rows, nested);
    final targets = <RelationKey, List<Object>>{};
    for (var i = 0; i < rows.length; i++) {
      targets.putIfAbsent(matched[i], () => []).add(entities[i]);
    }
    return targets;
  }

  Future<List<Map<String, Object?>>> _rows(
    RelationMapping relation,
    Set<RelationKey> keys,
  ) async {
    final target = relation.target;
    final query = Query.from(target.table)
        .select(target.columns)
        .whereIn(relation.targetColumn, keys.map((key) => key.value));
    if (relation.isToMany) query.orderBy(target.idColumn);
    final built = query.build(_driver.dialect);
    final result = await _driver.query(built.sql, parameters: built.parameters);
    return result.rows;
  }

  static RelationKey _keyOf(
    RelationMapping relation,
    Map<String, Object?> row,
    Set<RelationKey> requested,
  ) {
    final key = RelationKey.read(
      relation.target,
      relation.targetField,
      row,
      relation: relation.label,
    );
    if (key != null && requested.contains(key)) return key;
    throw MappingException(
      'Cannot include ${relation.label}: the query matched a '
      '${relation.target.entity} row whose "${relation.targetColumn}" is not '
      'exactly any of the "${relation.ownerColumn}" values it was given. The '
      'database treats them as equal, but the letter case, the padding or the '
      'column type differs. Store both columns with the same type and in the '
      'same form.',
    );
  }
}
