import 'package:ratel_orm/ratel_orm.dart';
import 'package:test/test.dart';

void main() {
  test('leaves the foreign key field to the naming rules by default', () {
    const relation = ManyToOne();
    expect(relation.field, isNull);
  });

  test('carries an explicit foreign key field', () {
    const relation = ManyToOne(field: 'writerId');
    expect(relation.field, 'writerId');
  });
}
