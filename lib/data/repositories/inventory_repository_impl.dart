import 'package:drift/drift.dart';
import 'package:pabili/data/local/database/app_database.dart';
import 'package:pabili/data/local/dao/inventory_dao.dart';
import 'package:pabili/data/remote/supabase/supabase_service.dart';
import 'package:pabili/data/sync/sync_service.dart';
import 'package:pabili/domain/entities/customer.dart';
import 'package:pabili/domain/repositories/inventory_repository.dart';
import 'package:pabili/domain/value_objects/result.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'inventory_repository_impl.g.dart';

@riverpod
InventoryRepository inventoryRepository(InventoryRepositoryRef ref) {
  return InventoryRepositoryImpl(
    database: ref.watch(appDatabaseProvider),
    supabaseService: ref.watch(supabaseServiceProvider),
    syncService: ref.watch(syncServiceProvider),
  );
}

class InventoryRepositoryImpl implements InventoryRepository {
  final AppDatabase _database;
  final SupabaseService _supabaseService;
  final SyncService _syncService;

  InventoryRepositoryImpl({
    required AppDatabase database,
    required SupabaseService supabaseService,
    required SyncService syncService,
  })  : _database = database,
        _supabaseService = supabaseService,
        _syncService = syncService;

  InventoryDao get _inventoryDao => _database.inventoryDao;

  @override
  Future<Result<List<StockMovement>>> getStockMovements({
    String? productId,
    String? variantId,
    StockMovementType? type,
    DateTime? fromDate,
    DateTime? toDate,
    String? referenceId,
    int? limit,
    int? offset,
  }) async {
    try {
      final movements = await _inventoryDao.getStockMovements(
        productId: productId,
        variantId: variantId,
        type: type,
        fromDate: fromDate,
        toDate: toDate,
        referenceId: referenceId,
        limit: limit,
        offset: offset,
      );
      return Success(movements);
    } catch (e, stackTrace) {
      return Failure(AppException.databaseError('Failed to get stock movements', e, stackTrace));
    }
  }

  @override
  Future<Result<StockMovement>> createStockMovement(StockMovement movement) async {
    try {
      await _inventoryDao.insertStockMovement(movement);

      // Update product/variant stock
      if (movement.variantId != null) {
        await _database.productDao.updateVariantStock(
          movement.variantId!,
          movement.quantityAfter,
        );
      } else if (movement.productId != null) {
        await _database.productDao.updateProductStock(
          movement.productId!,
          movement.quantityAfter,
        );
      }

      // Queue for sync
      await _syncService.queueOperation(
        tableName: 'stock_movements',
        operation: SyncOperation.insert,
        recordId: movement.id,
        payload: movement.toSupabaseJson(),
      );

      return Success(movement);
    } catch (e, stackTrace) {
      return Failure(AppException.databaseError('Failed to create stock movement', e, stackTrace));
    }
  }

  @override
  Future<Result<void>> adjustStock({
    required String productId,
    String? variantId,
    required int newQuantity,
    required String reason,
    String? userId,
    String? referenceId,
  }) async {
    try {
      int currentQuantity;
      if (variantId != null) {
        final variant = await _database.productDao.getVariantById(variantId);
        if (variant == null) {
          return Failure(AppException.notFoundError('Variant not found'));
        }
        currentQuantity = variant.stockQuantity;
      } else {
        final product = await _database.productDao.getProductById(productId);
        if (product == null) {
          return Failure(AppException.notFoundError('Product not found'));
        }
        currentQuantity = product.stockQuantity;
      }

      final movement = StockMovement(
        id: _generateId(),
        productId: productId,
        variantId: variantId,
        type: newQuantity > currentQuantity ? StockMovementType.adjustmentIn : StockMovementType.adjustmentOut,
        quantityChange: newQuantity - currentQuantity,
        quantityBefore: currentQuantity,
        quantityAfter: newQuantity,
        reason: reason,
        referenceId: referenceId,
        userId: userId,
        createdAt: DateTime.now(),
      );

      return await createStockMovement(movement);
    } catch (e, stackTrace) {
      return Failure(AppException.databaseError('Failed to adjust stock', e, stackTrace));
    }
  }

  @override
  Future<Result<void>> transferStock({
    required String productId,
    String? variantId,
    required int quantity,
    required String fromLocation,
    required String toLocation,
    String? userId,
    String? referenceId,
  }) async {
    try {
      // Create out movement
      final outMovement = StockMovement(
        id: _generateId(),
        productId: productId,
        variantId: variantId,
        type: StockMovementType.transferOut,
        quantityChange: -quantity,
        quantityBefore: 0, // Will be calculated
        quantityAfter: 0,
        reason: 'Transfer to $toLocation',
        referenceId: referenceId,
        userId: userId,
        createdAt: DateTime.now(),
      );

      // Create in movement
      final inMovement = StockMovement(
        id: _generateId(),
        productId: productId,
        variantId: variantId,
        type: StockMovementType.transferIn,
        quantityChange: quantity,
        quantityBefore: 0,
        quantityAfter: 0,
        reason: 'Transfer from $fromLocation',
        referenceId: referenceId,
        userId: userId,
        createdAt: DateTime.now(),
      );

      await _inventoryDao.insertStockMovement(outMovement);
      await _inventoryDao.insertStockMovement(inMovement);

      await _syncService.queueOperation(
        tableName: 'stock_movements',
        operation: SyncOperation.insert,
        recordId: outMovement.id,
        payload: outMovement.toSupabaseJson(),
      );
      await _syncService.queueOperation(
        tableName: 'stock_movements',
        operation: SyncOperation.insert,
        recordId: inMovement.id,
        payload: inMovement.toSupabaseJson(),
      );

      return const Success(null);
    } catch (e, stackTrace) {
      return Failure(AppException.databaseError('Failed to transfer stock', e, stackTrace));
    }
  }

  @override
  Future<Result<List<StockAdjustment>>> getStockAdjustments({
    DateTime? fromDate,
    DateTime? toDate,
    String? userId,
    int? limit,
    int? offset,
  }) async {
    try {
      final adjustments = await _inventoryDao.getStockAdjustments(
        fromDate: fromDate,
        toDate: toDate,
        userId: userId,
        limit: limit,
        offset: offset,
      );
      return Success(adjustments);
    } catch (e, stackTrace) {
      return Failure(AppException.databaseError('Failed to get stock adjustments', e, stackTrace));
    }
  }

  @override
  Future<Result<StockAdjustment>> createStockAdjustment(StockAdjustment adjustment) async {
    try {
      await _inventoryDao.insertStockAdjustment(adjustment);

      await _syncService.queueOperation(
        tableName: 'stock_adjustments',
        operation: SyncOperation.insert,
        recordId: adjustment.id,
        payload: adjustment.toSupabaseJson(),
      );

      return Success(adjustment);
    } catch (e, stackTrace) {
      return Failure(AppException.databaseError('Failed to create stock adjustment', e, stackTrace));
    }
  }

  @override
  Future<Result<List<ReorderReport>>> getReorderReport() async {
    try {
      final report = await _inventoryDao.getReorderReport();
      return Success(report);
    } catch (e, stackTrace) {
      return Failure(AppException.databaseError('Failed to get reorder report', e, stackTrace));
    }
  }

  @override
  Future<Result<List<LowStockAlert>>> getLowStockAlerts() async {
    try {
      final alerts = await _inventoryDao.getLowStockAlerts();
      return Success(alerts);
    } catch (e, stackTrace) {
      return Failure(AppException.databaseError('Failed to get low stock alerts', e, stackTrace));
    }
  }

  @override
  Future<Result<InventorySummary>> getInventorySummary() async {
    try {
      final summary = await _inventoryDao.getInventorySummary();
      return Success(summary);
    } catch (e, stackTrace) {
      return Failure(AppException.databaseError('Failed to get inventory summary', e, stackTrace));
    }
  }

  @override
  Future<Result<void>> syncFromRemote() async {
    try {
      final lastSync = await _database.settingsDao.getSetting('inventory_last_sync');
      final lastSyncTime = lastSync != null ? DateTime.parse(lastSync.value) : null;

      // Sync stock movements
      final movementsResponse = await _supabaseService.client
          .from('stock_movements')
          .select()
          .gte('updated_at', lastSyncTime?.toIso8601String() ?? '1970-01-01')
          .order('updated_at');

      for (final json in movementsResponse) {
        final movement = StockMovement.fromSupabaseJson(json);
        final localMovement = await _inventoryDao.getStockMovementById(movement.id);
        if (localMovement == null) {
          await _inventoryDao.insertStockMovement(movement);
        }
      }

      // Sync stock adjustments
      final adjustmentsResponse = await _supabaseService.client
          .from('stock_adjustments')
          .select()
          .gte('updated_at', lastSyncTime?.toIso8601String() ?? '1970-01-01')
          .order('updated_at');

      for (final json in adjustmentsResponse) {
        final adjustment = StockAdjustment.fromSupabaseJson(json);
        final localAdjustment = await _inventoryDao.getStockAdjustmentById(adjustment.id);
        if (localAdjustment == null) {
          await _inventoryDao.insertStockAdjustment(adjustment);
        }
      }

      await _database.settingsDao.setSetting(
        Setting(key: 'inventory_last_sync', value: DateTime.now().toIso8601String()),
      );

      return const Success(null);
    } catch (e, stackTrace) {
      return Failure(AppException.syncError('Failed to sync inventory from remote', e, stackTrace));
    }
  }

  String _generateId() => DateTime.now().millisecondsSinceEpoch.toString();
}