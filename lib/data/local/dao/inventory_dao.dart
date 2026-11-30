import 'package:drift/drift.dart';
import '../database/app_database.dart';

part 'inventory_dao.g.dart';

@DriftAccessor(tables: [StockMovements, StockLevels, Products, ProductVariants, Users])
class InventoryDao extends DatabaseAccessor<AppDatabase> with _$InventoryDaoMixin {
  InventoryDao(super.db);

  // ===========================================================================
  // STOCK MOVEMENTS
  // ===========================================================================

  Future<List<StockMovement>> getMovementsForProduct(int productId, {int? variantId, int limit = 50}) {
    final query = select(stockMovements)
      ..where((m) => m.productId.equals(productId));
    if (variantId != null) {
      query.where((m) => m.variantId.equals(variantId));
    }
    query.orderBy([(m) => OrderingTerm.desc(m.createdAt)]);
    query.limit(limit);
    return query.get();
  }

  Future<List<StockMovement>> getMovementsByDateRange(DateTime start, DateTime end, {String? type, int? limit}) {
    final query = select(stockMovements)
      ..where((m) => m.createdAt.isBetweenValues(start, end));
    if (type != null) {
      query.where((m) => m.type.equals(type));
    }
    query.orderBy([(m) => OrderingTerm.desc(m.createdAt)]);
    if (limit != null) query.limit(limit);
    return query.get();
  }

  Future<List<StockMovement>> getMovementsByType(String type, {DateTime? start, DateTime? end, int? limit}) {
    final query = select(stockMovements)..where((m) => m.type.equals(type));
    if (start != null) {
      query.where((m) => m.createdAt.isBiggerOrEqualValue(start));
    }
    if (end != null) {
      query.where((m) => m.createdAt.isSmallerOrEqualValue(end));
    }
    query.orderBy([(m) => OrderingTerm.desc(m.createdAt)]);
    if (limit != null) query.limit(limit);
    return query.get();
  }

  Future<int> recordMovement(StockMovementsCompanion movement) {
    return into(stockMovements).insert(movement);
  }

  Future<void> recordMovements(List<StockMovementsCompanion> movements) {
    return batch((batch) {
      batch.insertAll(stockMovements, movements);
    });
  }

  // ===========================================================================
  // STOCK ADJUSTMENTS
  // ===========================================================================

  Future<void> adjustStock({
    required int productId,
    required int quantity, // positive for in, negative for out
    required String type, // adjustment, transfer, return
    String? reason,
    String? referenceId,
    int? userId,
    int? variantId,
  }) {
    return transaction(() async {
      // Get current stock level
      final currentLevel = await db.productDao.getStockLevel(productId, variantId: variantId);
      final previousQuantity = currentLevel?.quantity ?? 0;
      final newQuantity = (previousQuantity + quantity).clamp(0, 999999);

      // Update stock level
      await db.productDao.adjustStock(productId, quantity, variantId: variantId);

      // Record movement
      await recordMovement(StockMovementsCompanion.insert(
        uuid: const Uuid().v4(),
        productId: productId,
        variantId: variantId != null ? Value(variantId) : const Value.absent(),
        type: type,
        quantity: quantity.abs(),
        previousQuantity: previousQuantity,
        newQuantity: newQuantity,
        reason: reason != null ? Value(reason) : const Value.absent(),
        referenceId: referenceId != null ? Value(referenceId) : const Value.absent(),
        userId: userId != null ? Value(userId) : const Value.absent(),
      ));
    });
  }

  Future<void> transferStock({
    required int productId,
    required int quantity,
    required int fromLocationId,
    required int toLocationId,
    String? reason,
    int? userId,
    int? variantId,
  }) {
    // For multi-location support (future)
    return adjustStock(
      productId: productId,
      quantity: -quantity,
      type: 'transfer',
      reason: 'Transfer out to location $toLocationId${reason != null ? ': $reason' : ''}',
      referenceId: 'transfer_${fromLocationId}_$toLocationId',
      userId: userId,
      variantId: variantId,
    );
  }

  // ===========================================================================
  // STOCK LEVELS QUERIES
  // ===========================================================================

  Future<List<StockLevelWithProduct>> getAllStockLevels({bool lowStockOnly = false}) {
    final query = select(stockLevels).join([
      innerJoin(products, products.id.equalsExp(stockLevels.productId)),
      leftOuterJoin(productVariants, productVariants.id.equalsExp(stockLevels.variantId)),
    ])
      ..where(products.isActive.equals(true) & products.trackStock.equals(true))
      ..orderBy([OrderingTerm.asc(products.name)]);

    if (lowStockOnly) {
      query.where(stockLevels.quantity.isLessThanOrEqualTo(products.minStock));
    }

    return query.map((row) {
      final stock = row.readTable(stockLevels);
      final product = row.readTable(products);
      final variant = row.readTableOrNull(productVariants);
      return StockLevelWithProduct(
        stockLevel: stock,
        product: product,
        variant: variant,
      );
    }).get();
  }

  Stream<List<StockLevelWithProduct>> watchAllStockLevels({bool lowStockOnly = false}) {
    final query = select(stockLevels).join([
      innerJoin(products, products.id.equalsExp(stockLevels.productId)),
      leftOuterJoin(productVariants, productVariants.id.equalsExp(stockLevels.variantId)),
    ])
      ..where(products.isActive.equals(true) & products.trackStock.equals(true))
      ..orderBy([OrderingTerm.asc(products.name)]);

    if (lowStockOnly) {
      query.where(stockLevels.quantity.isLessThanOrEqualTo(products.minStock));
    }

    return query.map((row) {
      final stock = row.readTable(stockLevels);
      final product = row.readTable(products);
      final variant = row.readTableOrNull(productVariants);
      return StockLevelWithProduct(
        stockLevel: stock,
        product: product,
        variant: variant,
      );
    }).watch();
  }

  Future<int> getTotalStockValue() {
    return customSelect(
      '''
      SELECT SUM(sl.quantity * COALESCE(pv.cost_price, p.cost_price)) as total
      FROM stock_levels sl
      JOIN products p ON sl.product_id = p.id
      LEFT JOIN product_variants pv ON sl.variant_id = pv.id
      WHERE p.is_active = 1 AND p.track_stock = 1
      ''',
    ).map((row) => row.read<double>('total') ?? 0).getSingle();
  }

  Future<Map<String, int>> getStockByCategory() {
    return customSelect(
      '''
      SELECT c.name, SUM(sl.quantity) as total
      FROM stock_levels sl
      JOIN products p ON sl.product_id = p.id
      JOIN categories c ON p.category_id = c.id
      WHERE p.is_active = 1 AND p.track_stock = 1
      GROUP BY c.name
      ORDER BY total DESC
      ''',
    ).map((row) => MapEntry(row.read<String>('name'), row.read<int>('total'))).get()
      .then((entries) => Map.fromEntries(entries));
  }

  // ===========================================================================
  // REORDER / LOW STOCK
  // ===========================================================================

  Future<List<ReorderItem>> getReorderItems() {
    return customSelect(
      '''
      SELECT p.id, p.name, p.sku, p.min_stock, sl.quantity,
             COALESCE(pv.cost_price, p.cost_price) as cost_price
      FROM stock_levels sl
      JOIN products p ON sl.product_id = p.id
      LEFT JOIN product_variants pv ON sl.variant_id = pv.id
      WHERE p.is_active = 1 AND p.track_stock = 1
      AND sl.quantity <= p.min_stock
      ORDER BY (sl.quantity * 1.0 / p.min_stock) ASC
      ''',
    ).map((row) => ReorderItem(
      productId: row.read<int>('id'),
      name: row.read<String>('name'),
      sku: row.read<String>('sku'),
      minStock: row.read<int>('min_stock'),
      currentStock: row.read<int>('quantity'),
      costPrice: row.read<double>('cost_price'),
    )).get();
  }

  Future<List<StockMovementSummary>> getMovementSummary(DateTime start, DateTime end) {
    return customSelect(
      '''
      SELECT type, COUNT(*) as count, SUM(quantity) as total_qty
      FROM stock_movements
      WHERE created_at BETWEEN ? AND ?
      GROUP BY type
      ''',
      variables: [Variable(start), Variable(end)],
    ).map((row) => StockMovementSummary(
      type: row.read<String>('type'),
      count: row.read<int>('count'),
      totalQuantity: row.read<int>('total_qty'),
    )).get();
  }
}

// ===========================================================================
// RESULT CLASSES
// ===========================================================================

class StockLevelWithProduct {
  final StockLevel stockLevel;
  final Product product;
  final ProductVariant? variant;

  StockLevelWithProduct({
    required this.stockLevel,
    required this.product,
    this.variant,
  });

  int get availableQuantity => stockLevel.quantity - stockLevel.reserved;
  bool get isLowStock => availableQuantity <= product.minStock;
  bool get isOutOfStock => availableQuantity <= 0;
  String get displayName => variant != null ? '${product.name} - ${variant!.name}' : product.name;
  String? get sku => variant?.sku ?? product.sku;
  double get costPrice => variant?.costPrice ?? product.costPrice ?? 0;
  double get stockValue => availableQuantity * costPrice;
}

class ReorderItem {
  final int productId;
  final String name;
  final String sku;
  final int minStock;
  final int currentStock;
  final double costPrice;

  ReorderItem({
    required this.productId,
    required this.name,
    required this.sku,
    required this.minStock,
    required this.currentStock,
    required this.costPrice,
  });

  int get shortage => minStock - currentStock;
  double get estimatedCost => shortage * costPrice;
  double get stockRatio => currentStock / minStock;
}

class StockMovementSummary {
  final String type;
  final int count;
  final int totalQuantity;

  StockMovementSummary({
    required this.type,
    required this.count,
    required this.totalQuantity,
  });
}