import 'package:ratel_orm/ratel_orm.dart';
import 'package:ratel_orm/testing.dart';

final class RecordingFakeDriver extends FakeDriver {
  final List<BuiltQuery> queries = [];

  List<String> get statements => [for (final query in queries) query.sql];

  @override
  Future<QueryResult> query(String sql, {Map<String, Object?>? parameters}) {
    queries.add(BuiltQuery(sql, parameters ?? const {}));
    return super.query(sql, parameters: parameters);
  }
}
