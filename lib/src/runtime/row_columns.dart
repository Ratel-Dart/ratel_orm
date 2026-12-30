import '../exceptions/mapping_exception.dart';
import 'entity_mapping.dart';

abstract final class RowColumns {
  static String? keyOf(
    EntityMapping entity,
    String field,
    Map<String, Object?> row,
  ) {
    final column = entity.columnOf(field);
    if (row.containsKey(column)) return column;
    final folded = column.toLowerCase();
    final matches = [
      for (final key in row.keys)
        if (key.toLowerCase() == folded) key,
    ];
    if (matches.length > 1) {
      throw MappingException(
        'Cannot map ${entity.entity}.$field: the row has no column '
        '"$column", and ${matches.map((key) => '"$key"').join(', ')} differ '
        'from it only in letter case.',
      );
    }
    return matches.isEmpty ? null : matches.single;
  }
}
