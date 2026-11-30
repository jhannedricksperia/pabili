import 'package:dartz/dartz.dart' hide Task;
import 'package:uuid/uuid.dart';
import '../../domain/repositories/product_repository.dart';
import '../../domain/entities/product.dart';
import '../../domain/entities/category.dart';
import '../../domain/value_objects/result.dart';
import '../../domain/value_objects/pagination.dart';
import '../../data/local/dao/product_dao.dart';
import '../../data/local/database/app_database.dart';
import '../../data/remote/supabase/supabase_service.dart';
import '../../core/network/connectivity_service.dart';
import '../../core/errors/app_exceptions.dart';
import '../../core/constants/app_constants.dart';

class ProductRepositoryImpl implements ProductRepository {
  final ProductDao _dao;
  final AppDatabase _db;
  final SupabaseService _supabase;
  final ConnectivityService _connectivity;
  final Uuid _uuid = const Uuid();

  ProductRepositoryImpl(this._supabase, this._db, this._connectivity)
      : _dao = _db.productDao;

  // ===========================================================================
  // CATEGORIES
  // ===========================================================================

  @override
  Future<Result<List<Category>>> getAllCategories({bool activeOnly = true}) async {
    try {
      final categories = await _dao.getAllCategories(activeOnly: activeOnly);
      return Success(categories.map(_mapCategory).toList());
    } catch (e, st) {
      return Failure(DatabaseException('Failed to get categories', originalError: e, stackTrace: st));
    }
  }

  @override
  Stream<List<Category>> watchAllCategories({bool activeOnly = true}) {
    return _dao.watchAllCategories(activeOnly: activeOnly).map(
      (categories) => categories.map(_mapCategory).toList(),
    );
  }

  @override
  Future<Result<Category?>> getCategoryById(int id) async {
    try {
      final category = await _dao.getCategoryById(id);
      return Success(category != null ? _mapCategory(category) : null);
    } catch (e, st) {
      return Failure(DatabaseException('Failed to get category', originalError: e, stackTrace: st));
    }
  }

  @override
  Future<Result<Category?>> getCategoryByUuid(String uuid) async {
    try {
      final category = await _dao.getCategoryByUuid(uuid);
      return Success(category != null ? _mapCategory(category) : null);
    } catch (e, st) {
      return Failure(DatabaseException('Failed to get category', originalError: e, stackTrace: st));
    }
  }

  @override
  Future<Result<int>> createCategory(Category category) async {
    try {
      final companion = _toCategoryCompanion(category);
      final id = await _dao.insertCategory(companion);
      await _queueSync('categories', category.uuid, 'insert', companion.toJson());
      return Success(id);
    } catch (e, st) {
      return Failure(DatabaseException('Failed to create category', originalError: e, stackTrace: st));
    }
  }

  @override
  Future<Result<bool>> updateCategory(Category category) async {
    try {
      final companion = _toCategoryCompanion(category.copyWith(updatedAt: DateTime.now(), version: category.version + 1));
      final success = await _dao.updateCategory(companion);
      if (success) {
        await _queueSync('categories', category.uuid, 'update', companion.toJson());
      }
      return Success(success);
    } catch (e, st) {
      return Failure(DatabaseException('Failed to update category', originalError: e, stackTrace: st));
    }
  }

  @override
  Future<Result<int>> deleteCategory(int id) async {
    try {
      final category = await _dao.getCategoryById(id);
      if (category == null) {
        return Failure(RecordNotFoundException('Category not found'));
      }
      final result = await _dao.deleteCategory(id);
      await _queueSync('categories', category.uuid, 'delete', {'id': id});
      return Success(result);
    } catch (e, st) {
      return Failure(DatabaseException('Failed to delete category', originalError: e, stackTrace: st));
    }
  }

  // ===========================================================================
  // PRODUCTS
  // ===========================================================================

  @override
  Future<Result<List<Product>>> getAllProducts({
    bool activeOnly = true,
    int? categoryId,
    String? searchQuery,
    Pagination? pagination,
  }) async {
    try {
      final products = await _dao.getAllProducts(
        activeOnly: activeOnly,
        categoryId: categoryId,
        searchQuery: searchQuery,
        limit: pagination?.limit,
        offset: pagination?.offset,
      );
      return Success(products.map(_mapProduct).toList());
    } catch (e, st) {
      return Failure(DatabaseException('Failed to get products', originalError: e, stackTrace: st));
    }
  }

  @override
  Stream<List<Product>> watchAllProducts({
    bool activeOnly = true,
    int? categoryId,
    String? searchQuery,
  }) {
    return _dao.watchAllProducts(
      activeOnly: activeOnly,
      categoryId: categoryId,
      searchQuery: searchQuery,
    ).map((products) => products.map(_mapProduct).toList());
  }

  @override
  Future<Result<Product?>> getProductById(int id) async {
    try {
      final product = await _dao.getProductById(id);
      return Success(product != null ? _mapProduct(product) : null);
    } catch (e, st) {
      return Failure(DatabaseException('Failed to get product', originalError: e, stackTrace: st));
    }
  }

  @override
  Future<Result<Product?>> getProductByUuid(String uuid) async {
    try {
      final product = await _dao.getProductByUuid(uuid);
      return Success(product != null ? _mapProduct(product) : null);
    } catch (e, st) {
      return Failure(DatabaseException('Failed to get product', originalError: e, stackTrace: st));
    }
  }

  @override
  Future<Result<Product?>> getProductBySku(String sku) async {
    try {
      final product = await _dao.getProductBySku(sku);
      return Success(product != null ? _mapProduct(product) : null);
    } catch (e, st) {
      return Failure(DatabaseException('Failed to get product by SKU', originalError: e, stackTrace: st));
    }
  }

  @override
  Future<Result<Product?>> getProductByBarcode(String barcode) async {
    try {
      final product = await _dao.getProductByBarcode(barcode);
      return Success(product != null ? _mapProduct(product) : null);
    } catch (e, st) {
      return Failure(DatabaseException('Failed to get product by barcode', originalError: e, stackTrace: st));
    }
  }

  @override
  Future<Result<List<Product>>> getProductsByBarcode(String barcode) async {
    try {
      final products = await _dao.getProductsByBarcode(barcode);
      return Success(products.map(_mapProduct).toList());
    } catch (e, st) {
      return Failure(DatabaseException('Failed to get products by barcode', originalError: e, stackTrace: st));
    }
  }

  @override
  Future<Result<List<Product>>> getFeaturedProducts({int limit = 10}) async {
    try {
      final products = await _dao.getFeaturedProducts(limit: limit);
      return Success(products.map(_mapProduct).toList());
    } catch (e, st) {
      return Failure(DatabaseException('Failed to get featured products', originalError: e, stackTrace: st));
    }
  }

  @override
  Future<Result<List<Product>>> getLowStockProducts({int? threshold}) async {
    try {
      final products = await _dao.getLowStockProducts(threshold: threshold);
      return Success(products.map(_mapProduct).toList());
    } catch (e, st) {
      return Failure(DatabaseException('Failed to get low stock products', originalError: e, stackTrace: st));
    }
  }

  @override
  Future<Result<int>> createProduct(Product product) async {
    try {
      return await _db.transaction(() async {
        final companion = _toProductCompanion(product);
        final id = await _dao.insertProduct(companion);

        // Create variants
        for (final variant in product.variants) {
          final variantComp = _toVariantCompanion(variant.copyWith(productId: id));
          await _dao.insertVariant(variantComp);
        }

        await _queueSync('products', product.uuid, 'insert', companion.toJson());
        return Success(id);
      });
    } catch (e, st) {
      return Failure(DatabaseException('Failed to create product', originalError: e, stackTrace: st));
    }
  }

  @override
  Future<Result<bool>> updateProduct(Product product) async {
    try {
      return await _db.transaction(() async {
        final companion = _toProductCompanion(product.copyWith(
          updatedAt: DateTime.now(),
          version: product.version + 1,
        ));
        final success = await _dao.updateProduct(companion);

        // Update variants
        for (final variant in product.variants) {
          final variantComp = _toVariantCompanion(variant.copyWith(
            updatedAt: DateTime.now(),
            version: variant.version + 1,
          ));
          if (variant.id == 0) {
            await _dao.insertVariant(variantComp.copyWith(productId: Value(companion.id.value)));
          } else {
            await _dao.updateVariant(variantComp);
          }
        }

        if (success) {
          await _queueSync('products', product.uuid, 'update', companion.toJson());
        }
        return Success(success);
      });
    } catch (e, st) {
      return Failure(DatabaseException('Failed to update product', originalError: e, stackTrace: st));
    }
  }

  @override
  Future<Result<int>> deleteProduct(int id) async {
    try {
      final product = await _dao.getProductById(id);
      if (product == null) {
        return Failure(RecordNotFoundException('Product not found'));
      }
      final result = await _dao.deleteProduct(id);
      await _queueSync('products', product.uuid, 'delete', {'id': id});
      return Success(result);
    } catch (e, st) {
      return Failure(DatabaseException('Failed to delete product', originalError: e, stackTrace: st));
    }
  }

  // ===========================================================================
  // VARIANTS
  // ===========================================================================

  @override
  Future<Result<List<ProductVariant>>> getVariantsByProductId(int productId) async {
    try {
      final variants = await _dao.getVariantsByProductId(productId);
      return Success(variants.map(_mapVariant).toList());
    } catch (e, st) {
      return Failure(DatabaseException('Failed to get variants', originalError: e, stackTrace: st));
    }
  }

  @override
  Future<Result<ProductVariant?>> getVariantById(int id) async {
    try {
      final variant = await _dao.getVariantById(id);
      return Success(variant != null ? _mapVariant(variant) : null);
    } catch (e, st) {
      return Failure(DatabaseException('Failed to get variant', originalError: e, stackTrace: st));
    }
  }

  @override
  Future<Result<ProductVariant?>> getVariantByUuid(String uuid) async {
    try {
      final variant = await _dao.getVariantByUuid(uuid);
      return Success(variant != null ? _mapVariant(variant) : null);
    } catch (e, st) {
      return Failure(DatabaseException('Failed to get variant', originalError: e, stackTrace: st));
    }
  }

  @override
  Future<Result<ProductVariant?>> getVariantBySku(String sku) async {
    try {
      final variant = await _dao.getVariantBySku(sku);
      return Success(variant != null ? _mapVariant(variant) : null);
    } catch (e, st) {
      return Failure(DatabaseException('Failed to get variant by SKU', originalError: e, stackTrace: st));
    }
  }

  @override
  Future<Result<ProductVariant?>> getVariantByBarcode(String barcode) async {
    try {
      final variant = await _dao.getVariantByBarcode(barcode);
      return Success(variant != null ? _mapVariant(variant) : null);
    } catch (e, st) {
      return Failure(DatabaseException('Failed to get variant by barcode', originalError: e, stackTrace: st));
    }
  }

  @override
  Future<Result<int>> createVariant(ProductVariant variant) async {
    try {
      final companion = _toVariantCompanion(variant);
      final id = await _dao.insertVariant(companion);
      await _queueSync('product_variants', variant.uuid, 'insert', companion.toJson());
      return Success(id);
    } catch (e, st) {
      return Failure(DatabaseException('Failed to create variant', originalError: e, stackTrace: st));
    }
  }

  @override
  Future<Result<bool>> updateVariant(ProductVariant variant) async {
    try {
      final companion = _toVariantCompanion(variant.copyWith(
        updatedAt: DateTime.now(),
        version: variant.version + 1,
      ));
      final success = await _dao.updateVariant(companion);
      if (success) {
        await _queueSync('product_variants', variant.uuid, 'update', companion.toJson());
      }
      return Success(success);
    } catch (e, st) {
      return Failure(DatabaseException('Failed to update variant', originalError: e, stackTrace: st));
    }
  }

  @override
  Future<Result<int>> deleteVariant(int id) async {
    try {
      final variant = await _dao.getVariantById(id);
      if (variant == null) {
        return Failure(RecordNotFoundException('Variant not found'));
      }
      final result = await _dao.deleteVariant(id);
      await _queueSync('product_variants', variant.uuid, 'delete', {'id': id});
      return Success(result);
    } catch (e, st) {
      return Failure(DatabaseException('Failed to delete variant', originalError: e, stackTrace: st));
    }
  }

  // ===========================================================================
  // SEARCH
  // ===========================================================================

  @override
  Future<Result<List<ProductSearchResult>>> searchProducts(String query, {int limit = 20}) async {
    try {
      if (query.trim().isEmpty) return Success([]);

      // Check if it's a barcode/SKU first
      if (query.length >= 8 && RegExp(r'^[0-9]+$').hasMatch(query)) {
        final byBarcode = await searchByBarcodeOrSku(query);
        if (byBarcode.isSuccess && byBarcode.value.isNotEmpty) {
          return Success(byBarcode.value.map((p) => ProductSearchResult(product: p)).toList());
        }
      }

      final results = await _dao.searchProductsWithVariants(query);
      return Success(results.take(limit).map((r) => ProductSearchResult(
        product: _mapProduct(r.product),
        variant: r.variant != null ? _mapVariant(r.variant!) : null,
      )).toList());
    } catch (e, st) {
      return Failure(DatabaseException('Search failed', originalError: e, stackTrace: st));
    }
  }

  @override
  Future<Result<List<Product>>> searchByBarcodeOrSku(String code) async {
    try {
      final products = await _dao.searchByBarcodeOrSku(code);
      final variants = await _dao.searchVariantsByBarcodeOrSku(code);

      final results = <Product>[];
      results.addAll(products.map(_mapProduct));
      for (final variant in variants) {
        final product = await _dao.getProductById(variant.productId);
        if (product != null) {
          final mapped = _mapProduct(product);
          // Create a virtual product for this variant
          results.add(mapped.copyWith(
            variants: [_mapVariant(variant)],
          ));
        }
      }
      return Success(results);
    } catch (e, st) {
      return Failure(DatabaseException('Barcode/SKU search failed', originalError: e, stackTrace: st));
    }
  }

  // ===========================================================================
  // STOCK
  // ===========================================================================

  @override
  Future<Result<int>> getStockLevel(int productId, {int? variantId}) async {
    try {
      final level = await _dao.getStockLevel(productId, variantId: variantId);
      return Success(level?.quantity ?? 0);
    } catch (e, st) {
      return Failure(DatabaseException('Failed to get stock level', originalError: e, stackTrace: st));
    }
  }

  @override
  Stream<int?> watchStockLevel(int productId, {int? variantId}) {
    return _dao.watchStockLevel(productId, variantId: variantId).map((level) => level?.quantity);
  }

  @override
  Future<Result<void>> adjustStock(int productId, int quantity, {int? variantId}) async {
    try {
      await _dao.adjustStock(productId, quantity, variantId: variantId);
      return const Success(null);
    } catch (e, st) {
      if (e is ArgumentError) {
        return Failure(InsufficientStockException(
          available: 0,
          requested: quantity.abs(),
        ));
      }
      return Failure(DatabaseException('Failed to adjust stock', originalError: e, stackTrace: st));
    }
  }

  // ===========================================================================
  // SYNC
  // ===========================================================================

  @override
  Future<Result<void>> upsertFromRemote(List<ProductRemoteDto> products) async {
    try {
      await _db.transaction(() async {
        for (final dto in products) {
          // Check if exists
          final existing = await _dao.getProductByUuid(dto.uuid);

          // Find or create category
          int? categoryId;
          if (dto.categoryUuid != null) {
            final cat = await _dao.getCategoryByUuid(dto.categoryUuid!);
            if (cat == null) {
              // Create placeholder category
              final newCat = await _dao.insertCategory(CategoriesCompanion.insert(
                uuid: dto.categoryUuid!,
                name: 'Unknown',
                sortOrder: 0,
                syncStatus: Value('synced'),
              ));
              categoryId = newCat;
            } else {
              categoryId = cat.id;
            }
          }

          final companion = ProductsCompanion(
            uuid: Value(dto.uuid),
            sku: Value(dto.sku),
            barcode: dto.barcode != null ? Value(dto.barcode!) : const Value.absent(),
            name: Value(dto.name),
            description: dto.description != null ? Value(dto.description!) : const Value.absent(),
            categoryId: categoryId != null ? Value(categoryId) : const Value.absent(),
            price: Value(dto.price),
            costPrice: dto.costPrice != null ? Value(dto.costPrice!) : const Value.absent(),
            taxRate: Value(dto.taxRate),
            unit: Value(dto.unit),
            trackStock: Value(dto.trackStock),
            minStock: Value(dto.minStock),
            imageUrl: dto.imageUrl != null ? Value(dto.imageUrl!) : const Value.absent(),
            isActive: Value(dto.isActive),
            isFeatured: Value(dto.isFeatured),
            updatedAt: Value(dto.updatedAt),
            syncStatus: const Value('synced'),
            version: Value(dto.version),
          );

          if (existing == null) {
            await _dao.insertProduct(companion);
          } else {
            await _dao.updateProduct(companion.copyWith(id: Value(existing.id)));
          }
        }
      });
      return const Success(null);
    } catch (e, st) {
      return Failure(DatabaseException('Failed to upsert from remote', originalError: e, stackTrace: st));
    }
  }

  @override
  Future<Result<List<ProductRemoteDto>>> getPendingSync() async {
    // Get products with pending sync status
    try {
      final products = await (_db.select(_db.products)
        ..where((p) => p.syncStatus.equals('pending') | p.syncStatus.equals('failed'))
      ).get();
      return Success(products.map(_toRemoteDto).toList());
    } catch (e, st) {
      return Failure(DatabaseException('Failed to get pending sync', originalError: e, stackTrace: st));
    }
  }

  @override
  Future<Result<void>> markSynced(List<String> uuids) async {
    try {
      await _db.batch((batch) {
        for (final uuid in uuids) {
          batch.update(_db.products,
            ProductsCompanion(
              syncStatus: const Value('synced'),
              version: _db.products.version.plus(1),
            ),
            where: (p) => p.uuid.equals(uuid),
          );
        }
      });
      return const Success(null);
    } catch (e, st) {
      return Failure(DatabaseException('Failed to mark synced', originalError: e, stackTrace: st));
    }
  }

  @override
  Future<Result<void>> markSyncFailed(List<String> uuids, String error) async {
    try {
      await _db.batch((batch) {
        for (final uuid in uuids) {
          batch.update(_db.products,
            ProductsCompanion(
              syncStatus: const Value('failed'),
              version: _db.products.version.plus(1),
            ),
            where: (p) => p.uuid.equals(uuid),
          );
        }
      });
      return const Success(null);
    } catch (e, st) {
      return Failure(DatabaseException('Failed to mark sync failed', originalError: e, stackTrace: st));
    }
  }

  // ===========================================================================
  // HELPERS
  // ===========================================================================

  Category _mapCategory(CategoryTableData data) => Category(
    id: data.id,
    uuid: data.uuid,
    name: data.name,
    description: data.description,
    imageUrl: data.imageUrl,
    sortOrder: data.sortOrder,
    isActive: data.isActive,
    createdAt: data.createdAt,
    updatedAt: data.updatedAt,
  );

  Product _mapProduct(ProductTableData data) => Product(
    id: data.id,
    uuid: data.uuid,
    sku: data.sku,
    barcode: data.barcode,
    name: data.name,
    description: data.description,
    categoryId: data.categoryId,
    price: data.price,
    costPrice: data.costPrice,
    taxRate: data.taxRate,
    unit: data.unit,
    trackStock: data.trackStock,
    minStock: data.minStock,
    imageUrl: data.imageUrl,
    isActive: data.isActive,
    isFeatured: data.isFeatured,
    createdAt: data.createdAt,
    updatedAt: data.updatedAt,
    variants: [], // Loaded separately
  );

  ProductVariant _mapVariant(ProductVariantTableData data) => ProductVariant(
    id: data.id,
    uuid: data.uuid,
    productId: data.productId,
    name: data.name,
    sku: data.sku,
    barcode: data.barcode,
    price: data.price,
    costPrice: data.costPrice,
    stock: data.stock,
    minStock: data.minStock,
    isActive: data.isActive,
    createdAt: data.createdAt,
    updatedAt: data.updatedAt,
  );

  CategoriesCompanion _toCategoryCompanion(Category category) => CategoriesCompanion(
    id: category.id > 0 ? Value(category.id) : const Value.absent(),
    uuid: Value(category.uuid),
    name: Value(category.name),
    description: category.description != null ? Value(category.description!) : const Value.absent(),
    imageUrl: category.imageUrl != null ? Value(category.imageUrl!) : const Value.absent(),
    sortOrder: Value(category.sortOrder),
    isActive: Value(category.isActive),
    updatedAt: Value(category.updatedAt),
    syncStatus: const Value('pending'),
    version: Value(category.version),
  );

  ProductsCompanion _toProductCompanion(Product product) => ProductsCompanion(
    id: product.id > 0 ? Value(product.id) : const Value.absent(),
    uuid: Value(product.uuid),
    sku: Value(product.sku),
    barcode: product.barcode != null ? Value(product.barcode!) : const Value.absent(),
    name: Value(product.name),
    description: product.description != null ? Value(product.description!) : const Value.absent(),
    categoryId: product.categoryId != null ? Value(product.categoryId!) : const Value.absent(),
    price: Value(product.price),
    costPrice: product.costPrice != null ? Value(product.costPrice!) : const Value.absent(),
    taxRate: Value(product.taxRate),
    unit: Value(product.unit),
    trackStock: Value(product.trackStock),
    minStock: Value(product.minStock),
    imageUrl: product.imageUrl != null ? Value(product.imageUrl!) : const Value.absent(),
    isActive: Value(product.isActive),
    isFeatured: Value(product.isFeatured),
    updatedAt: Value(product.updatedAt),
    syncStatus: const Value('pending'),
    version: Value(product.version),
  );

  ProductVariantsCompanion _toVariantCompanion(ProductVariant variant) => ProductVariantsCompanion(
    id: variant.id > 0 ? Value(variant.id) : const Value.absent(),
    uuid: Value(variant.uuid),
    productId: Value(variant.productId),
    name: Value(variant.name),
    sku: Value(variant.sku),
    barcode: variant.barcode != null ? Value(variant.barcode!) : const Value.absent(),
    price: Value(variant.price),
    costPrice: variant.costPrice != null ? Value(variant.costPrice!) : const Value.absent(),
    stock: Value(variant.stock),
    minStock: Value(variant.minStock),
    isActive: Value(variant.isActive),
    updatedAt: Value(variant.updatedAt),
    syncStatus: const Value('pending'),
    version: Value(variant.version),
  );

  ProductRemoteDto _toRemoteDto(ProductTableData data) => ProductRemoteDto(
    uuid: data.uuid,
    sku: data.sku,
    barcode: data.barcode,
    name: data.name,
    description: data.description,
    categoryUuid: null, // Would need to join
    price: data.price,
    costPrice: data.costPrice,
    taxRate: data.taxRate,
    unit: data.unit,
    trackStock: data.trackStock,
    minStock: data.minStock,
    imageUrl: data.imageUrl,
    isActive: data.isActive,
    isFeatured: data.isFeatured,
    updatedAt: data.updatedAt,
    version: data.version,
  );

  Future<void> _queueSync(String table, String uuid, String operation, Map<String, dynamic> data) async {
    if (!_connectivity.isOnline) return;
    await _db.settingsDao.addToSyncQueue(
      tableName: table,
      recordUuid: uuid,
      operation: operation,
      data: data,
    );
  }
}