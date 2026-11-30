import 'package:freezed_annotation/freezed_annotation.dart';

part 'product.freezed.dart';
part 'product.g.dart';

@freezed
abstract class Category with _$Category {
  const factory Category({
    required int id,
    required String uuid,
    required String name,
    String? description,
    String? imageUrl,
    required int sortOrder,
    required bool isActive,
    required DateTime createdAt,
    required DateTime updatedAt,
  }) = _Category;

  factory Category.fromJson(Map<String, dynamic> json) => _$CategoryFromJson(json);

  const Category._();

  Category copyWith({
    int? id,
    String? uuid,
    String? name,
    String? description,
    String? imageUrl,
    int? sortOrder,
    bool? isActive,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return Category(
      id: id ?? this.id,
      uuid: uuid ?? this.uuid,
      name: name ?? this.name,
      description: description ?? this.description,
      imageUrl: imageUrl ?? this.imageUrl,
      sortOrder: sortOrder ?? this.sortOrder,
      isActive: isActive ?? this.isActive,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}

@freezed
abstract class Product with _$Product {
  const factory Product({
    required int id,
    required String uuid,
    required String sku,
    String? barcode,
    required String name,
    String? description,
    int? categoryId,
    required double price,
    double? costPrice,
    required double taxRate,
    required String unit,
    required bool trackStock,
    required int minStock,
    String? imageUrl,
    required bool isActive,
    required bool isFeatured,
    required DateTime createdAt,
    required DateTime updatedAt,
    @Default([]) List<ProductVariant> variants,
    int? version,
    String? syncStatus,
  }) = _Product;

  factory Product.fromJson(Map<String, dynamic> json) => _$ProductFromJson(json);

  const Product._();

  // Computed properties
  double get margin => costPrice != null && costPrice! > 0
      ? ((price - costPrice!) / price * 100)
      : 0;

  double get markup => costPrice != null && costPrice! > 0
      ? ((price - costPrice!) / costPrice! * 100)
      : 0;

  bool get hasVariants => variants.isNotEmpty;

  ProductVariant? get defaultVariant => variants.isNotEmpty ? variants.first : null;

  String get displayName => hasVariants ? '$name (${variants.first.name})' : name;

  Product copyWith({
    int? id,
    String? uuid,
    String? sku,
    String? barcode,
    String? name,
    String? description,
    int? categoryId,
    double? price,
    double? costPrice,
    double? taxRate,
    String? unit,
    bool? trackStock,
    int? minStock,
    String? imageUrl,
    bool? isActive,
    bool? isFeatured,
    DateTime? createdAt,
    DateTime? updatedAt,
    List<ProductVariant>? variants,
    int? version,
    String? syncStatus,
  }) {
    return Product(
      id: id ?? this.id,
      uuid: uuid ?? this.uuid,
      sku: sku ?? this.sku,
      barcode: barcode ?? this.barcode,
      name: name ?? this.name,
      description: description ?? this.description,
      categoryId: categoryId ?? this.categoryId,
      price: price ?? this.price,
      costPrice: costPrice ?? this.costPrice,
      taxRate: taxRate ?? this.taxRate,
      unit: unit ?? this.unit,
      trackStock: trackStock ?? this.trackStock,
      minStock: minStock ?? this.minStock,
      imageUrl: imageUrl ?? this.imageUrl,
      isActive: isActive ?? this.isActive,
      isFeatured: isFeatured ?? this.isFeatured,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      variants: variants ?? this.variants,
      version: version ?? this.version,
      syncStatus: syncStatus ?? this.syncStatus,
    );
  }
}

@freezed
abstract class ProductVariant with _$ProductVariant {
  const factory ProductVariant({
    required int id,
    required String uuid,
    required int productId,
    required String name,
    required String sku,
    String? barcode,
    required double price,
    double? costPrice,
    required int stock,
    required int minStock,
    required bool isActive,
    required DateTime createdAt,
    required DateTime updatedAt,
    int? version,
    String? syncStatus,
  }) = _ProductVariant;

  factory ProductVariant.fromJson(Map<String, dynamic> json) => _$ProductVariantFromJson(json);

  const ProductVariant._();

  double get margin => costPrice != null && costPrice! > 0
      ? ((price - costPrice!) / price * 100)
      : 0;

  bool get isLowStock => stock <= minStock;
  bool get isOutOfStock => stock <= 0;

  ProductVariant copyWith({
    int? id,
    String? uuid,
    int? productId,
    String? name,
    String? sku,
    String? barcode,
    double? price,
    double? costPrice,
    int? stock,
    int? minStock,
    bool? isActive,
    DateTime? createdAt,
    DateTime? updatedAt,
    int? version,
    String? syncStatus,
  }) {
    return ProductVariant(
      id: id ?? this.id,
      uuid: uuid ?? this.uuid,
      productId: productId ?? this.productId,
      name: name ?? this.name,
      sku: sku ?? this.sku,
      barcode: barcode ?? this.barcode,
      price: price ?? this.price,
      costPrice: costPrice ?? this.costPrice,
      stock: stock ?? this.stock,
      minStock: minStock ?? this.minStock,
      isActive: isActive ?? this.isActive,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      version: version ?? this.version,
      syncStatus: syncStatus ?? this.syncStatus,
    );
  }
}