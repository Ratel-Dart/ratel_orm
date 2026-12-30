import 'package:ratel_orm/ratel_orm.dart';
import 'package:test/test.dart';

void main() {
  test('leaves the foreign key field to the naming rules by default', () {
    const relation = OneToMany();
    expect(relation.mappedBy, isNull);
  });

  test('carries an explicit foreign key field of the child', () {
    const relation = OneToMany(mappedBy: 'authorId');
    expect(relation.mappedBy, 'authorId');
  });
}
