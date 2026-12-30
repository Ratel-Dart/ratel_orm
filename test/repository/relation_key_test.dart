import 'dart:typed_data';

import 'package:ratel_orm/ratel_orm.dart';
import 'package:ratel_orm/src/repository/relation_key.dart';
import 'package:ratel_orm/src/runtime/entity_mapping.dart';
import 'package:test/test.dart';

import '../support/fixtures/definitions/post_definition.dart';

void main() {
  test('one key in the forms drivers return is the same key', () {
    final forms = [7, BigInt.from(7), '7', 7.0].map(RelationKey.new).toSet();
    expect(forms, hasLength(1));
    expect(
      RelationKey(BigInt.parse('9' * 30)),
      RelationKey('9' * 30),
    );
  });

  test('bytes compare by content', () {
    expect(
      RelationKey(Uint8List.fromList([1, 2, 3])),
      RelationKey(Uint8List.fromList([1, 2, 3])),
    );
    expect(
      RelationKey(Uint8List.fromList([1, 2, 3])),
      isNot(RelationKey(Uint8List.fromList([1, 2]))),
    );
  });

  test('text compares exactly', () {
    expect(RelationKey('a'), isNot(RelationKey('A')));
    expect(RelationKey('07'), isNot(RelationKey('7')));
    expect(RelationKey(7.5), isNot(RelationKey(7)));
  });

  test('keeps a value the drivers can bind', () {
    expect(RelationKey(BigInt.from(7)).value, isA<int>());
    expect(RelationKey('7').value, '7');
  });

  group('read', () {
    final posts = EntityMapping.of(PostDefinition.value);

    RelationKey? read(Map<String, Object?> row) =>
        RelationKey.read(posts, 'authorId', row, relation: 'Post.author');

    test('reads the column of the field in any letter case', () {
      expect(read({'author_id': 7}), RelationKey(7));
      expect(read({'AUTHOR_ID': 7}), RelationKey(7));
      expect(read({'author_id': null}), isNull);
    });

    test('refuses a row without the column', () {
      expect(
        () => read({'id': 1}),
        throwsA(isA<MappingException>().having(
          (error) => error.message,
          'message',
          'Cannot include Post.author: the Post row has no column '
              '"author_id", which links the relation. Make the query return '
              'it.',
        )),
      );
    });
  });
}
