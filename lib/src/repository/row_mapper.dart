import '../exceptions/mapping_exception.dart';
import '../runtime/entity_mapping.dart';
import '../runtime/entity_row.dart';

abstract final class RowMapper {
  static Object map(
    EntityMapping entity,
    Map<String, Object?> row, {
    Map<String, Object?> relations = const {},
  }) {
    final definition = entity.definition;
    try {
      return definition.fromRow(
        EntityRow(definition, row, relations: relations),
      );
    } on MappingException {
      rethrow;
    } catch (error) {
      throw MappingException(
        'Failed to map a row onto ${entity.type}: $error',
        cause: error,
      );
    }
  }
}
