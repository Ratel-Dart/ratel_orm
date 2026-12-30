import 'package:ratel_orm/ratel_orm.dart';

@Entity(table: 'categories')
final class Category {
  const Category({
    required this.code,
    this.parentCode,
    this.parent,
    this.children = const [],
  });

  @Id()
  final String code;
  final String? parentCode;
  @ManyToOne(field: 'parentCode')
  final Category? parent;
  @OneToMany(mappedBy: 'parentCode')
  final List<Category> children;
}
