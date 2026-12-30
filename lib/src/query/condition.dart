import '../dialect/sql_dialect.dart';

class Condition {
  final String column;

  final String operator;

  final Object? value;

  final String connector;

  const Condition(this.column, this.operator, this.value, this.connector);

  String render(SqlDialect dialect, String Function(Object? value) bind) =>
      '${dialect.quoteIdentifier(column)} $operator ${bind(value)}';
}
