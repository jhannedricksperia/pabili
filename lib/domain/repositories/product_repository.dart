import 'package:dartz/dartz.dart' hide Task;
import '../../data/local/database/app_database.dart';
import '../entities/product.dart';
import '../entities/category.dart';
import '../value_objects/result.dart';
import '../value_objects/pagination.dart';

abstract class ProductRepository {
  // Categories
  Future<Result<List<Category>>> getAllCategories({bool activeOnly = true});
  Stream<List<Category>> watchAllCategories({bool activeOnly = true});
  Future<Result<Category?>> getCategoryById(int id);
  Future<Result<Category?>> getCategoryByUuid(String uuid);
  Future<Result<int>> createCategory(Category category);
  Future<Result<bool>> updateCategory(Category category);
  Future<Result<int>> deleteCategory(int id);

  // Products
  Future<Result<List<Product>>> getAllProducts({
    bool activeOnly = true,
    int? categoryId,
    String? searchQuery,
    Pagination? pagination,
  });
  Stream<List<Product>> watchAllProducts({
    bool activeOnly = true,
    int? categoryId,
    String? searchQuery,
  });
  Future<Result<Product?>> getProductById(int id);
  Future<Result<Product?>> getProductByUuid(String uuid);
  Future<Result<Product?>> getProductBySku(String sku);
  Future<Result<Product?>> getProductByBarcode(String barcode);
  Future<Result<List<Product>>> getProductsByBarcode(String barcode);
  Future<Result<List<Product>>> getFeaturedProducts({int limit = 10});
  Future<Result<List<Product>>> getLowStockProducts({int? threshold});
  Future<Result<int>> createProduct(Product product);
  Future<Result<bool>> updateProduct(Product product);
  Future<Result<int>> deleteProduct(int id);

  // Variants
  Future<Result<List<ProductVariant>>> getVariantsByProductId(int productId);
  Future<Result<ProductVariant?>> getVariantById(int id);
  Future<Result<ProductVariant?>> getVariantByUuid(String uuid);
  Future<Result<ProductVariant?>> getVariantBySku(String sku);
  Future<Result<ProductVariant?>> getVariantByBarcode(String barcode);
  Future<Result<int>> createVariant(ProductVariant variant);
  Future<Result<bool>> updateVariant(ProductVariant variant);
  Future<Result<int>> deleteVariant(int id);

  // Search
  Future<Result<List<ProductSearchResult>>> searchProducts(String query, {int limit = 20});
  Future<Result<List<Product>>> searchByBarcodeOrSku(String code);

  // Stock
  Future<Result<int>> getStockLevel(int productId, {int? variantId});
  Stream<int?> watchStockLevel(int productId, {int? variantId});
  Future<Result<void>> adjustStock(int productId, int quantity, {int? variantId});

  // Sync
  Future<Result<void>> upsertFromRemote(List<ProductRemoteDto> products);
  Future<Result<List<ProductRemoteDto>>> getPendingSync();
  Future<Result<void>> markSynced(List<String> uuids);
  Future<Result<void>> markSyncFailed(List<String> uuids, String error);
}

// Remote DTOs for sync
class ProductRemoteDto {
  final String uuid;
  final String sku;
  final String? barcode;
  final String name;
  final String? description;
  final String? categoryUuid;
  final double price;
  final double? costPrice;
  final double taxRate;
  final String unit;
  final bool trackStock;
  final int minStock;
  final String? imageUrl;
  final bool isActive;
  final bool isFeatured;
  final DateTime updatedAt;
  final int version;

  ProductRemoteDto({
    required this.uuid,
    required this.sku,
    this.barcode,
    required this.name,
    this.description,
    this.categoryUuid,
    required this.price,
    this.costPrice,
    required this.taxRate,
    required this.unit,
    required this.trackStock,
    required this.minStock,
    this.imageUrl,
    required this.isActive,
    required this.isFeatured,
    required this.updatedAt,
    required this.version,
  });

  factory ProductRemoteDto.fromJson(Map<String, dynamic> json) => ProductRemoteDto(
    uuid: json['uuid'],
    sku: json['sku'],
    barcode: json['barcode'],
    name: json['name'],
    description: json['description'],
    categoryUuid: json['category_uuid'],
    price: (json['price'] as num).toDouble(),
    costPrice: (json['cost_price'] as num?)?.toDouble(),
    taxRate: (json['tax_rate'] as num).toDouble(),
    unit: json['unit'] ?? 'pcs',
    trackStock: json['track_stock'] ?? true,
    minStock: json['min_stock'] ?? 5,
    imageUrl: json['image_url'],
    isActive: json['is_active'] ?? true,
    isFeatured: json['is_featured'] ?? false,
    updatedAt: DateTime.parse(json['updated_at']),
    version: json['version'] ?? 1,
  );

  Map<String, dynamic> toJson() => {
    'uuid': uuid,
    'sku': sku,
    'barcode': barcode,
    'name': name,
    'description': description,
    'category_uuid': categoryUuid,
    'price': price,
    'cost_price': costPrice,
    'tax_rate': taxRate,
    'unit': unit,
    'track_stock': trackStock,
    'min_stock': minStock,
    'image_url': imageUrl,
    'is_active': isActive,
    'is_featured': isFeatured,
    'updated_at': updatedAt.toIso8601String(),
    'version': version,
  };
}

class CategoryRemoteDto {
  final String uuid;
  final String name;
  final String? description;
  final String? imageUrl;
  final int sortOrder;
  final bool isActive;
  final DateTime updatedAt;
  final int version;

  CategoryRemoteDto({
    required this.uuid,
    required this.name,
    this.description,
    this.imageUrl,
    required this.sortOrder,
    required this.isActive,
    required this.updatedAt,
    required this.version,
  });

  factory CategoryRemoteDto.fromJson(Map<String, dynamic> json) => CategoryRemoteDto(
    uuid: json['uuid'],
    name: json['name'],
    description: json['description'],
    imageUrl: json['image_url'],
    sortOrder: json['sort_order'] ?? 0,
    isActive: json['is_active'] ?? true,
    updatedAt: DateTime.parse(json['updated_at']),
    version: json['version'] ?? 1,
  );

  Map<String, dynamic> toJson() => {
    'uuid': uuid,
    'name': name,
    'description': description,
    'image_url': imageUrl,
    'sort_order': sortOrder,
    'is_active': isActive,
    'updated_at': updatedAt.toIso8601String(),
    'version': version,
  };
}

class ProductSearchResult {
  final Product product;
  final ProductVariant? variant;

  ProductSearchResult({required this.product, this.variant});

  String get displayName => variant != null ? '${product.name} - ${variant!.name}' : product.name;
  double get price => variant?.price ?? product.price;
  String? get sku => variant?.sku ?? product.sku;
  String? get barcode => variant?.barcode ?? product.barcode;
}