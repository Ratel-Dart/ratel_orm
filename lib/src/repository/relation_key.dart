import '../exceptions/mapping_exception.dart';
import '../runtime/entity_mapping.dart';
import '../runtime/row_columns.dart';

final class RelationKey {
  const RelationKey._(this.value, this._text);

  factory RelationKey(Object value) => RelationKey._(
        value is BigInt && value.isValidInt ? value.toInt() : value,
        value is double && value == value.roundToDouble()
            ? value.toStringAsFixed(0)
            : '$value',
      );

  final Object value;
  final String _text;

  static RelationKey? read(
    EntityMapping entity,
    String field,
    Map<String, Object?> row, {
    required String relation,
  }) {
    final column = RowColumns.keyOf(entity, field, row);
    if (column == null) {
      throw MappingException(
        'Cannot include $relation: the ${entity.entity} row has no column '
        '"${entity.columnOf(field)}", which links the relation. Make the '
        'query return it.',
      );
    }
    final value = row[column];
    return value == null ? null : RelationKey(value);
  }

  @override
  bool operator ==(Object other) =>
      other is RelationKey && other._text == _text;

  @override
  int get hashCode => _text.hashCode;
}
