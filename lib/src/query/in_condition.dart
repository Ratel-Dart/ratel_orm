import '../dialect/sql_dialect.dart';
import 'condition.dart';

class InCondition extends Condition {
  final List<Object?> values;

  const InCondition(String column, this.values, String connector)
      : super(column, 'IN', values, connector);

  @override
  String render(SqlDialect dialect, String Function(Object? value) bind) =>
      values.isEmpty
          ? '1 = 0'
          : '${dialect.quoteIdentifier(column)} $operator '
              '(${values.map(bind).join(', ')})';
}
