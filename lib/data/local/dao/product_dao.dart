import 'package:drift/drift.dart';
import '../database/app_database.dart';

part 'product_dao.g.dart';

@DriftAccessor(tables: [Products, ProductVariants, Categories, StockLevels])
class ProductDao extends DatabaseAccessor<AppDatabase> with _$ProductDaoMixin {
  ProductDao(super.db);

  // ===========================================================================
  // CATEGORIES
  // ===========================================================================

  Future<List<Category>> getAllCategories({bool activeOnly = true}) {
    final query = select(categories);
    if (activeOnly) {
      query.where((c) => c.isActive.equals(true));
    }
    query.orderBy([(c) => OrderingTerm.asc(c.sortOrder), OrderingTerm.asc(c.name)]);
    return query.get();
  }

  Stream<List<Category>> watchAllCategories({bool activeOnly = true}) {
    final query = select(categories);
    if (activeOnly) {
      query.where((c) => c.isActive.equals(true));
    }
    query.orderBy([(c) => OrderingTerm.asc(c.sortOrder), OrderingTerm.asc(c.name)]);
    return query.watch();
  }

  Future<Category?> getCategoryById(int id) {
    return (select(categories)..where((c) => c.id.equals(id))).getSingleOrNull();
  }

  Future<Category?> getCategoryByUuid(String uuid) {
    return (select(categories)..where((c) => c.uuid.equals(uuid))).getSingleOrNull();
  }

  Future<int> insertCategory(CategoriesCompanion category) {
    return into(categories).insert(category);
  }

  Future<bool> updateCategory(CategoriesCompanion category) {
    return update(categories).replace(category);
  }

  Future<int> deleteCategory(int id) {
    return (delete(categories)..where((c) => c.id.equals(id))).go();
  }

  // ===========================================================================
  // PRODUCTS
  // ===========================================================================

  Future<List<Product>> getAllProducts({
    bool activeOnly = true,
    int? categoryId,
    String? searchQuery,
    int? limit,
    int? offset,
  }) {
    final query = select(products);
    if (activeOnly) {
      query.where((p) => p.isActive.equals(true));
    }
    if (categoryId != null) {
      query.where((p) => p.categoryId.equals(categoryId));
    }
    if (searchQuery != null && searchQuery.isNotEmpty) {
      query.where((p) =>
        p.name.like('%$searchQuery%') |
        p.sku.like('%$searchQuery%') |
        p.barcode.like('%$searchQuery%')
      );
    }
    query.orderBy([(p) => OrderingTerm.asc(p.name)]);
    if (limit != null) query.limit(limit, offset: offset);
    return query.get();
  }

  Stream<List<Product>> watchAllProducts({
    bool activeOnly = true,
    int? categoryId,
    String? searchQuery,
  }) {
    final query = select(products);
    if (activeOnly) {
      query.where((p) => p.isActive.equals(true));
    }
    if (categoryId != null) {
      query.where((p) => p.categoryId.equals(categoryId));
    }
    if (searchQuery != null && searchQuery.isNotEmpty) {
      query.where((p) =>
        p.name.like('%$searchQuery%') |
        p.sku.like('%$searchQuery%') |
        p.barcode.like('%$searchQuery%')
      );
    }
    query.orderBy([(p) => OrderingTerm.asc(p.name)]);
    return query.watch();
  }

  Future<Product?> getProductById(int id) {
    return (select(products)..where((p) => p.id.equals(id))).getSingleOrNull();
  }

  Future<Product?> getProductByUuid(String uuid) {
    return (select(products)..where((p) => p.uuid.equals(uuid))).getSingleOrNull();
  }

  Future<Product?> getProductBySku(String sku) {
    return (select(products)..where((p) => p.sku.equals(sku))).getSingleOrNull();
  }

  Future<Product?> getProductByBarcode(String barcode) {
    return (select(products)..where((p) => p.barcode.equals(barcode))).getSingleOrNull();
  }

  Future<List<Product>> getProductsByBarcode(String barcode) {
    return (select(products)..where((p) => p.barcode.equals(barcode))).get();
  }

  Future<List<Product>> getFeaturedProducts({int limit = 10}) {
    return (select(products)
      ..where((p) => p.isActive.equals(true) & p.isFeatured.equals(true))
      ..orderBy([(p) => OrderingTerm.asc(p.name)])
      ..limit(limit))
      .get();
  }

  Future<List<Product>> getLowStockProducts({int? threshold}) {
    // Join with stock levels to find low stock
    final query = select(products).join([
      leftOuterJoin(stockLevels, stockLevels.productId.equalsExp(products.id)),
    ])
      ..where(products.isActive.equals(true) & products.trackStock.equals(true))
      ..where(
        (stockLevels.quantity.isNull() | stockLevels.quantity.isLessThanOrEqualTo(
          threshold ?? products.minStock
        ))
      )
      ..orderBy([OrderingTerm.asc(products.name)]);

    return query.map((row) => row.readTable(products)).get();
  }

  Future<int> insertProduct(ProductsCompanion product) {
    return transaction(() async {
      final id = await into(products).insert(product);
      // Initialize stock level
      await into(stockLevels).insert(StockLevelsCompanion(
        productId: Value(id),
        quantity: const Value(0),
        reserved: const Value(0),
      ));
      return id;
    });
  }

  Future<bool> updateProduct(ProductsCompanion product) {
    return update(products).replace(product);
  }

  Future<int> deleteProduct(int id) {
    return transaction(() async {
      await (delete(stockLevels)..where((s) => s.productId.equals(id))).go();
      await (delete(productVariants)..where((v) => v.productId.equals(id))).go();
      return (delete(products)..where((p) => p.id.equals(id))).go();
    });
  }

  // Bulk operations for sync
  Future<void> upsertProducts(List<ProductsCompanion> productsList) {
    return batch((batch) {
      batch.insertAllOnConflictUpdate(this.products, productsList);
    });
  }

  // ===========================================================================
  // PRODUCT VARIANTS
  // ===========================================================================

  Future<List<ProductVariant>> getVariantsByProductId(int productId) {
    return (select(productVariants)
      ..where((v) => v.productId.equals(productId) & v.isActive.equals(true))
      ..orderBy([(v) => OrderingTerm.asc(v.name)]))
      .get();
  }

  Future<ProductVariant?> getVariantById(int id) {
    return (select(productVariants)..where((v) => v.id.equals(id))).getSingleOrNull();
  }

  Future<ProductVariant?> getVariantByUuid(String uuid) {
    return (select(productVariants)..where((v) => v.uuid.equals(uuid))).getSingleOrNull();
  }

  Future<ProductVariant?> getVariantBySku(String sku) {
    return (select(productVariants)..where((v) => v.sku.equals(sku))).getSingleOrNull();
  }

  Future<ProductVariant?> getVariantByBarcode(String barcode) {
    return (select(productVariants)..where((v) => v.barcode.equals(barcode))).getSingleOrNull();
  }

  Future<int> insertVariant(ProductVariantsCompanion variant) {
    return into(productVariants).insert(variant);
  }

  Future<bool> updateVariant(ProductVariantsCompanion variant) {
    return update(productVariants).replace(variant);
  }

  Future<int> deleteVariant(int id) {
    return (delete(productVariants)..where((v) => v.id.equals(id))).go();
  }

  // ===========================================================================
  // STOCK LEVELS
  // ===========================================================================

  Future<StockLevel?> getStockLevel(int productId, {int? variantId}) {
    final query = select(stockLevels)..where((s) => s.productId.equals(productId));
    if (variantId != null) {
      query.where((s) => s.variantId.equals(variantId));
    } else {
      query.where((s) => s.variantId.isNull());
    }
    return query.getSingleOrNull();
  }

  Stream<StockLevel?> watchStockLevel(int productId, {int? variantId}) {
    final query = select(stockLevels)..where((s) => s.productId.equals(productId));
    if (variantId != null) {
      query.where((s) => s.variantId.equals(variantId));
    } else {
      query.where((s) => s.variantId.isNull());
    }
    return query.watchSingleOrNull();
  }

  Future<Map<int, int>> getStockLevelsForProducts(List<int> productIds) {
    final query = select(stockLevels)..where((s) => s.productId.isIn(productIds) & s.variantId.isNull());
    return query.get().then((levels) => {
      for (final level in levels) level.productId: level.quantity,
    });
  }

  Future<void> adjustStock(int productId, int quantity, {int? variantId}) {
    return transaction(() async {
      final current = await getStockLevel(productId, variantId: variantId);
      final newQuantity = (current?.quantity ?? 0) + quantity;
      await into(stockLevels).insertOnConflictUpdate(StockLevelsCompanion(
        productId: Value(productId),
        variantId: variantId != null ? Value(variantId) : const Value.absent(),
        quantity: Value(newQuantity.clamp(0, 999999)),
        updatedAt: Value(DateTime.now()),
      ));
    });
  }

  Future<void> reserveStock(int productId, int quantity, {int? variantId}) {
    return transaction(() async {
      final current = await getStockLevel(productId, variantId: variantId);
      final available = (current?.quantity ?? 0) - (current?.reserved ?? 0);
      if (available < quantity) {
        throw ArgumentError('Insufficient stock: $available available, $quantity requested');
      }
      await into(stockLevels).insertOnConflictUpdate(StockLevelsCompanion(
        productId: Value(productId),
        variantId: variantId != null ? Value(variantId) : const Value.absent(),
        quantity: Value(current?.quantity ?? 0),
        reserved: Value((current?.reserved ?? 0) + quantity),
        updatedAt: Value(DateTime.now()),
      ));
    });
  }

  Future<void> releaseStock(int productId, int quantity, {int? variantId}) {
    return transaction(() async {
      final current = await getStockLevel(productId, variantId: variantId);
      await into(stockLevels).insertOnConflictUpdate(StockLevelsCompanion(
        productId: Value(productId),
        variantId: variantId != null ? Value(variantId) : const Value.absent(),
        quantity: Value(current?.quantity ?? 0),
        reserved: Value(((current?.reserved ?? 0) - quantity).clamp(0, 999999)),
        updatedAt: Value(DateTime.now()),
      ));
    });
  }

  // ===========================================================================
  // SEARCH
  // ===========================================================================

  Future<List<ProductWithVariant>> searchProductsWithVariants(String query) {
    final searchTerm = '%$query%';
    final productQuery = select(products).join([
      leftOuterJoin(productVariants, productVariants.productId.equalsExp(products.id)),
    ])
      ..where(
        products.isActive.equals(true) &
        (products.name.like(searchTerm) |
         products.sku.like(searchTerm) |
         products.barcode.like(searchTerm) |
         productVariants.name.like(searchTerm) |
         productVariants.sku.like(searchTerm) |
         productVariants.barcode.like(searchTerm))
      )
      ..limit(50);

    return productQuery.map((row) {
      final product = row.readTable(products);
      final variant = row.readTableOrNull(productVariants);
      return ProductWithVariant(product: product, variant: variant);
    }).get();
  }

  Future<List<Product>> searchByBarcodeOrSku(String code) {
    return (select(products)
      ..where((p) => p.isActive.equals(true) & (p.barcode.equals(code) | p.sku.equals(code)))
      ..limit(10))
      .get();
  }

  Future<List<ProductVariant>> searchVariantsByBarcodeOrSku(String code) {
    return (select(productVariants)
      ..where((v) => v.isActive.equals(true) & (v.barcode.equals(code) | v.sku.equals(code)))
      ..limit(10))
      .get();
  }
}

// Helper class for search results
class ProductWithVariant {
  final Product product;
  final ProductVariant? variant;

  ProductWithVariant({required this.product, this.variant});

  String get displayName => variant != null ? '${product.name} - ${variant!.name}' : product.name;
  double get price => variant?.price ?? product.price;
  String? get sku => variant?.sku ?? product.sku;
  String? get barcode => variant?.barcode ?? product.barcode;
  int get stock => variant?.stock ?? 0;
}