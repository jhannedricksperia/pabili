import 'package:pabili/domain/entities/customer.dart';
import 'package:pabili/domain/value_objects/result.dart';

abstract class InventoryRepository {
  Future<Result<List<StockMovement>>> getStockMovements({
    String? productId,
    String? variantId,
    StockMovementType? type,
    DateTime? fromDate,
    DateTime? toDate,
    String? referenceId,
    int? limit,
    int? offset,
  });

  Future<Result<StockMovement>> createStockMovement(StockMovement movement);

  Future<Result<void>> adjustStock({
    required String productId,
    String? variantId,
    required int newQuantity,
    required String reason,
    String? userId,
    String? referenceId,
  });

  Future<Result<void>> transferStock({
    required String productId,
    String? variantId,
    required int quantity,
    required String fromLocation,
    required String toLocation,
    String? userId,
    String? referenceId,
  });

  Future<Result<List<StockAdjustment>>> getStockAdjustments({
    DateTime? fromDate,
    DateTime? toDate,
    String? userId,
    int? limit,
    int? offset,
  });

  Future<Result<StockAdjustment>> createStockAdjustment(StockAdjustment adjustment);

  Future<Result<List<ReorderReport>>> getReorderReport();

  Future<Result<List<LowStockAlert>>> getLowStockAlerts();

  Future<Result<InventorySummary>> getInventorySummary();

  Future<Result<void>> syncFromRemote();
}