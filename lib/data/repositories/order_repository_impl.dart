import 'package:dartz/dartz.dart' hide Task;
import 'package:uuid/uuid.dart';
import '../../domain/repositories/order_repository.dart';
import '../../domain/entities/order.dart';
import '../../domain/value_objects/result.dart';
import '../../domain/value_objects/pagination.dart';
import '../../data/local/dao/order_dao.dart';
import '../../data/local/database/app_database.dart';
import '../../data/remote/supabase/supabase_service.dart';
import '../../core/network/connectivity_service.dart';
import '../../core/errors/app_exceptions.dart';

class OrderRepositoryImpl implements OrderRepository {
  final OrderDao _dao;
  final AppDatabase _db;
  final SupabaseService _supabase;
  final ConnectivityService _connectivity;
  final Uuid _uuid = const Uuid();

  OrderRepositoryImpl(this._supabase, this._db, this._connectivity)
      : _dao = _db.orderDao;

  // ===========================================================================
  // ORDERS
  // ===========================================================================

  @override
  Future<Result<List<Order>>> getRecentOrders({int limit = 50, int? offset}) async {
    try {
      final orders = await _dao.getRecentOrders(limit: limit, offset: offset);
      return Success(await _mapOrdersWithDetails(orders));
    } catch (e, st) {
      return Failure(DatabaseException('Failed to get recent orders', originalError: e, stackTrace: st));
    }
  }

  @override
  Stream<List<Order>> watchRecentOrders({int limit = 50}) {
    return _dao.watchRecentOrders(limit: limit).asyncMap((orders) async => await _mapOrdersWithDetails(orders));
  }

  @override
  Future<Result<Order?>> getOrderById(int id) async {
    try {
      final order = await _dao.getOrderWithDetails(id);
      return Success(order != null ? _mapOrderWithDetails(order) : null);
    } catch (e, st) {
      return Failure(DatabaseException('Failed to get order', originalError: e, stackTrace: st));
    }
  }

  @override
  Future<Result<Order?>> getOrderByUuid(String uuid) async {
    try {
      final order = await _dao.getOrderByUuid(uuid);
      if (order == null) return const Success(null);
      return getOrderById(order.id);
    } catch (e, st) {
      return Failure(DatabaseException('Failed to get order', originalError: e, stackTrace: st));
    }
  }

  @override
  Future<Result<Order?>> getOrderByNumber(String orderNumber) async {
    try {
      final order = await _dao.getOrderByNumber(orderNumber);
      if (order == null) return const Success(null);
      return getOrderById(order.id);
    } catch (e, st) {
      return Failure(DatabaseException('Failed to get order by number', originalError: e, stackTrace: st));
    }
  }

  @override
  Future<Result<List<Order>>> getOrdersByDateRange(DateTime start, DateTime end, {int? limit}) async {
    try {
      final orders = await _dao.getOrdersByDateRange(start, end, limit: limit);
      return Success(await _mapOrdersWithDetails(orders));
    } catch (e, st) {
      return Failure(DatabaseException('Failed to get orders by date range', originalError: e, stackTrace: st));
    }
  }

  @override
  Future<Result<List<Order>>> getTodayOrders() async {
    final now = DateTime.now();
    final start = DateTime(now.year, now.month, now.day);
    final end = start.add(const Duration(days: 1));
    return getOrdersByDateRange(start, end);
  }

  @override
  Future<Result<List<Order>>> getOrdersByStatus(String status, {int? limit}) async {
    try {
      final orders = await _dao.getOrdersByStatus(status, limit: limit);
      return Success(await _mapOrdersWithDetails(orders));
    } catch (e, st) {
      return Failure(DatabaseException('Failed to get orders by status', originalError: e, stackTrace: st));
    }
  }

  @override
  Future<Result<List<Order>>> getPendingSyncOrders({int limit = 100}) async {
    try {
      final orders = await _dao.getPendingSyncOrders(limit: limit);
      return Success(await _mapOrdersWithDetails(orders));
    } catch (e, st) {
      return Failure(DatabaseException('Failed to get pending sync orders', originalError: e, stackTrace: st));
    }
  }

  @override
  Future<Result<int>> createOrder(Order order) async {
    try {
      return await _db.transaction(() async {
        final orderComp = _toOrderCompanion(order);
        final orderId = await _dao.insertOrder(orderComp);

        final itemsComp = order.items.map((item) => _toOrderItemCompanion(item.copyWith(orderId: orderId))).toList();
        await _dao.insertOrderItems(itemsComp);

        final paymentsComp = order.paymentMethods.map((pm) => _toPaymentCompanion(Payment(
          id: 0,
          uuid: _uuid.v4(),
          orderId: orderId,
          method: pm.method,
          amount: pm.amount,
          reference: pm.reference,
          status: 'completed',
          terminalData: pm.metadata,
          createdAt: DateTime.now(),
        ))).toList();
        await _dao.insertPayments(paymentsComp);

        // Update stock and record movements
        for (final item in order.items) {
          await _db.productDao.adjustStock(item.productId, -item.quantity, variantId: item.variantId);

          await _db.stockMovementDao.recordMovement(StockMovementsCompanion.insert(
            uuid: _uuid.v4(),
            productId: item.productId,
            variantId: item.variantId != null ? Value(item.variantId!) : const Value.absent(),
            type: 'out',
            quantity: item.quantity,
            previousQuantity: 0,
            newQuantity: 0,
            reason: Value('Sale'),
            referenceId: Value(order.orderNumber),
            userId: order.userId != null ? Value(order.userId!) : const Value.absent(),
          ));
        }

        await _queueSync('orders', order.uuid, 'insert', orderComp.toJson());
        return Success(orderId);
      });
    } catch (e, st) {
      return Failure(DatabaseException('Failed to create order', originalError: e, stackTrace: st));
    }
  }

  @override
  Future<Result<bool>> updateOrderStatus(int id, String status, {DateTime? completedAt}) async {
    try {
      final result = await _dao.updateOrderStatus(id, status, completedAt: completedAt);
      if (result > 0) {
        await _queueSync('orders', '', 'update', {'id': id, 'status': status});
      }
      return Success(result > 0);
    } catch (e, st) {
      return Failure(DatabaseException('Failed to update order status', originalError: e, stackTrace: st));
    }
  }

  @override
  Future<Result<void>> refundOrder(int orderId, {String? reason}) async {
    try {
      return await _db.transaction(() async {
        final order = await _dao.getOrderWithDetails(orderId);
        if (order == null) {
          return Failure(RecordNotFoundException('Order not found'));
        }

        if (order.order.status != 'completed') {
          return Failure(BusinessLogicException('Only completed orders can be refunded'));
        }

        // Restore stock
        for (final item in order.items) {
          await _db.productDao.adjustStock(item.productId, item.quantity, variantId: item.variantId);

          await _db.stockMovementDao.recordMovement(StockMovementsCompanion.insert(
            uuid: _uuid.v4(),
            productId: item.productId,
            variantId: item.variantId != null ? Value(item.variantId!) : const Value.absent(),
            type: 'return',
            quantity: item.quantity,
            previousQuantity: 0,
            newQuantity: 0,
            reason: Value('Refund: $reason'),
            referenceId: Value(order.order.orderNumber),
            userId: order.order.userId != null ? Value(order.order.userId!) : const Value.absent(),
          ));
        }

        // Update order status
        await _dao.updateOrderStatus(orderId, 'refunded', completedAt: DateTime.now());

        // Record refund payments (negative amounts)
        for (final payment in order.payments) {
          await _dao.insertPayment(PaymentsCompanion.insert(
            uuid: _uuid.v4(),
            orderId: orderId,
            method: payment.method,
            amount: -payment.amount,
            reference: Value('Refund: ${payment.reference ?? ''}'),
            status: 'refunded',
            terminalData: Value(payment.terminalData ?? {}),
          ));
        }

        await _queueSync('orders', order.order.uuid, 'update', {'id': orderId, 'status': 'refunded'});
        return const Success(null);
      });
    } catch (e, st) {
      return Failure(DatabaseException('Failed to refund order', originalError: e, stackTrace: st));
    }
  }

  // ===========================================================================
  // REPORTS
  // ===========================================================================

  @override
  Future<Result<SalesSummary>> getSalesSummary(DateTime start, DateTime end) async {
    try {
      final summary = await _dao.getSalesSummary(start, end);
      return Success(summary);
    } catch (e, st) {
      return Failure(DatabaseException('Failed to get sales summary', originalError: e, stackTrace: st));
    }
  }

  @override
  Future<Result<List<TopProduct>>> getTopProducts(DateTime start, DateTime end, {int limit = 10}) async {
    try {
      final products = await _dao.getTopProducts(start, end, limit: limit);
      return Success(products);
    } catch (e, st) {
      return Failure(DatabaseException('Failed to get top products', originalError: e, stackTrace: st));
    }
  }

  @override
  Future<Result<Map<String, double>>> getSalesByPaymentMethod(DateTime start, DateTime end) async {
    try {
      final map = await _dao.getSalesByPaymentMethod(start, end);
      return Success(map);
    } catch (e, st) {
      return Failure(DatabaseException('Failed to get sales by payment method', originalError: e, stackTrace: st));
    }
  }

  @override
  Future<Result<List<HourlySales>>> getHourlySales(DateTime date) async {
    try {
      final hourly = await _dao.getHourlySales(date);
      return Success(hourly);
    } catch (e, st) {
      return Failure(DatabaseException('Failed to get hourly sales', originalError: e, stackTrace: st));
    }
  }

  // ===========================================================================
  // SYNC
  // ===========================================================================

  @override
  Future<Result<void>> upsertFromRemote(List<OrderRemoteDto> orders) async {
    try {
      await _db.transaction(() async {
        for (final dto in orders) {
          final existing = await _dao.getOrderByUuid(dto.uuid);
          final companion = _toOrderCompanionFromDto(dto);

          if (existing == null) {
            final orderId = await _dao.insertOrder(companion);
            // Insert items and payments...
          } else {
            await _dao.updateOrder(companion.copyWith(id: Value(existing.id)));
          }
        }
      });
      return const Success(null);
    } catch (e, st) {
      return Failure(DatabaseException('Failed to upsert orders from remote', originalError: e, stackTrace: st));
    }
  }

  @override
  Future<Result<List<OrderRemoteDto>>> getPendingSync() async {
    try {
      final orders = await _dao.getPendingSyncOrders();
      return Success(orders.map(_toRemoteDto).toList());
    } catch (e, st) {
      return Failure(DatabaseException('Failed to get pending sync orders', originalError: e, stackTrace: st));
    }
  }

  @override
  Future<Result<void>> markSynced(List<String> uuids) async {
    try {
      await _db.batch((batch) {
        for (final uuid in uuids) {
          batch.update(_db.orders,
            OrdersCompanion(
              syncStatus: const Value('synced'),
              syncedAt: Value(DateTime.now()),
              version: _db.orders.version.plus(1),
            ),
            where: (o) => o.uuid.equals(uuid),
          );
        }
      });
      return const Success(null);
    } catch (e, st) {
      return Failure(DatabaseException('Failed to mark orders synced', originalError: e, stackTrace: st));
    }
  }

  @override
  Future<Result<void>> markSyncFailed(List<String> uuids, String error) async {
    try {
      await _db.batch((batch) {
        for (final uuid in uuids) {
          batch.update(_db.orders,
            OrdersCompanion(
              syncStatus: const Value('failed'),
              version: _db.orders.version.plus(1),
            ),
            where: (o) => o.uuid.equals(uuid),
          );
        }
      });
      return const Success(null);
    } catch (e, st) {
      return Failure(DatabaseException('Failed to mark orders sync failed', originalError: e, stackTrace: st));
    }
  }

  // ===========================================================================
  // HELPERS
  // ===========================================================================

  Future<List<Order>> _mapOrdersWithDetails(List<OrderTableData> orders) async {
    final result = <Order>[];
    for (final o in orders) {
      final withDetails = await _dao.getOrderWithDetails(o.id);
      if (withDetails != null) {
        result.add(_mapOrderWithDetails(withDetails));
      }
    }
    return result;
  }

  Order _mapOrderWithDetails(OrderWithDetails details) {
    final order = _mapOrder(details.order);
    return order.copyWith(
      items: details.items.map(_mapOrderItem).toList(),
      payments: details.payments.map(_mapPayment).toList(),
      customer: details.customer,
      user: details.user,
    );
  }

  Order _mapOrder(OrderTableData data) => Order(
    id: data.id,
    uuid: data.uuid,
    orderNumber: data.orderNumber,
    userId: data.userId,
    customerId: data.customerId,
    status: data.status,
    subtotal: data.subtotal,
    discountTotal: data.discountTotal,
    taxTotal: data.taxTotal,
    total: data.total,
    paidAmount: data.paidAmount,
    changeAmount: data.changeAmount,
    paymentMethods: _parsePaymentMethods(data.paymentMethods),
    notes: data.notes,
    completedAt: data.completedAt,
    syncedAt: data.syncedAt,
    createdAt: data.createdAt,
    updatedAt: data.updatedAt,
    version: data.version,
    syncStatus: data.syncStatus,
  );

  OrderItem _mapOrderItem(OrderItemTableData data) => OrderItem(
    id: data.id,
    uuid: data.uuid,
    orderId: data.orderId,
    productId: data.productId,
    variantId: data.variantId,
    quantity: data.quantity,
    unitPrice: data.unitPrice,
    discount: data.discount,
    taxRate: data.taxRate,
    total: data.total,
    notes: data.notes,
    createdAt: data.createdAt,
    version: data.version,
    syncStatus: data.syncStatus,
  );

  Payment _mapPayment(PaymentTableData data) => Payment(
    id: data.id,
    uuid: data.uuid,
    orderId: data.orderId,
    method: data.method,
    amount: data.amount,
    reference: data.reference,
    status: data.status,
    terminalData: data.terminalData,
    createdAt: data.createdAt,
    version: data.version,
    syncStatus: data.syncStatus,
  );

  List<PaymentMethod> _parsePaymentMethods(dynamic data) {
    if (data == null) return [];
    if (data is List) {
      return data.map((e) => PaymentMethod.fromJson(e as Map<String, dynamic>)).toList();
    }
    return [];
  }

  OrdersCompanion _toOrderCompanion(Order order) => OrdersCompanion(
    uuid: Value(order.uuid),
    orderNumber: Value(order.orderNumber),
    userId: order.userId != null ? Value(order.userId!) : const Value.absent(),
    customerId: order.customerId != null ? Value(order.customerId!) : const Value.absent(),
    status: Value(order.status),
    subtotal: Value(order.subtotal),
    discountTotal: Value(order.discountTotal),
    taxTotal: Value(order.taxTotal),
    total: Value(order.total),
    paidAmount: Value(order.paidAmount),
    changeAmount: Value(order.changeAmount),
    paymentMethods: Value(order.paymentMethods.map((e) => e.toJson()).toList()),
    notes: order.notes != null ? Value(order.notes!) : const Value.absent(),
    completedAt: order.completedAt != null ? Value(order.completedAt!) : const Value.absent(),
    createdAt: Value(order.createdAt),
    updatedAt: Value(order.updatedAt),
    syncStatus: const Value('pending'),
    version: Value(order.version ?? 1),
  );

  OrderItemsCompanion _toOrderItemCompanion(OrderItem item) => OrderItemsCompanion(
    uuid: Value(item.uuid),
    orderId: Value(item.orderId),
    productId: Value(item.productId),
    variantId: item.variantId != null ? Value(item.variantId!) : const Value.absent(),
    quantity: Value(item.quantity),
    unitPrice: Value(item.unitPrice),
    discount: Value(item.discount),
    taxRate: Value(item.taxRate),
    total: Value(item.total),
    notes: item.notes != null ? Value(item.notes!) : const Value.absent(),
    createdAt: Value(item.createdAt),
    syncStatus: const Value('pending'),
    version: Value(item.version ?? 1),
  );

  PaymentsCompanion _toPaymentCompanion(Payment payment) => PaymentsCompanion(
    uuid: Value(payment.uuid),
    orderId: Value(payment.orderId),
    method: Value(payment.method),
    amount: Value(payment.amount),
    reference: payment.reference != null ? Value(payment.reference!) : const Value.absent(),
    status: Value(payment.status),
    terminalData: Value(payment.terminalData ?? {}),
    createdAt: Value(payment.createdAt),
    syncStatus: const Value('pending'),
    version: Value(payment.version ?? 1),
  );

  OrdersCompanion _toOrderCompanionFromDto(OrderRemoteDto dto) => OrdersCompanion(
    uuid: Value(dto.uuid),
    orderNumber: Value(dto.orderNumber),
    userId: dto.userId != null ? Value(dto.userId!) : const Value.absent(),
    customerId: dto.customerId != null ? Value(dto.customerId!) : const Value.absent(),
    status: Value(dto.status),
    subtotal: Value(dto.subtotal),
    discountTotal: Value(dto.discountTotal),
    taxTotal: Value(dto.taxTotal),
    total: Value(dto.total),
    paidAmount: Value(dto.paidAmount),
    changeAmount: Value(dto.changeAmount),
    paymentMethods: Value(dto.paymentMethods.map((e) => e.toJson()).toList()),
    notes: dto.notes != null ? Value(dto.notes!) : const Value.absent(),
    completedAt: dto.completedAt != null ? Value(dto.completedAt!) : const Value.absent(),
    syncedAt: dto.syncedAt != null ? Value(dto.syncedAt!) : const Value.absent(),
    createdAt: Value(dto.createdAt),
    updatedAt: Value(dto.updatedAt),
    syncStatus: const Value('synced'),
    version: Value(dto.version),
  );

  OrderRemoteDto _toRemoteDto(OrderTableData data) => OrderRemoteDto(
    uuid: data.uuid,
    orderNumber: data.orderNumber,
    userId: data.userId,
    customerId: data.customerId,
    status: data.status,
    subtotal: data.subtotal,
    discountTotal: data.discountTotal,
    taxTotal: data.taxTotal,
    total: data.total,
    paidAmount: data.paidAmount,
    changeAmount: data.changeAmount,
    paymentMethods: _parsePaymentMethods(data.paymentMethods)
        .map((e) => PaymentMethodRemoteDto(method: e.method, amount: e.amount, reference: e.reference, metadata: e.metadata))
        .toList(),
    notes: data.notes,
    completedAt: data.completedAt,
    syncedAt: data.syncedAt,
    createdAt: data.createdAt,
    updatedAt: data.updatedAt,
    version: data.version,
  );

  Future<void> _queueSync(String table, String uuid, String operation, Map<String, dynamic> data) async {
    if (!_connectivity.isOnline) return;
    if (uuid.isEmpty) return;
    await _db.settingsDao.addToSyncQueue(
      tableName: table,
      recordUuid: uuid,
      operation: operation,
      data: data,
    );
  }
}

// Remote DTOs
class OrderRemoteDto {
  final String uuid;
  final String orderNumber;
  final int? userId;
  final int? customerId;
  final String status;
  final double subtotal;
  final double discountTotal;
  final double taxTotal;
  final double total;
  final double paidAmount;
  final double changeAmount;
  final List<PaymentMethodRemoteDto> paymentMethods;
  final String? notes;
  final DateTime? completedAt;
  final DateTime? syncedAt;
  final DateTime createdAt;
  final DateTime updatedAt;
  final int version;

  OrderRemoteDto({
    required this.uuid,
    required this.orderNumber,
    this.userId,
    this.customerId,
    required this.status,
    required this.subtotal,
    required this.discountTotal,
    required this.taxTotal,
    required this.total,
    required this.paidAmount,
    required this.changeAmount,
    required this.paymentMethods,
    this.notes,
    this.completedAt,
    this.syncedAt,
    required this.createdAt,
    required this.updatedAt,
    required this.version,
  });
}

class PaymentMethodRemoteDto {
  final String method;
  final double amount;
  final String? reference;
  final Map<String, dynamic>? metadata;

  PaymentMethodRemoteDto({
    required this.method,
    required this.amount,
    this.reference,
    this.metadata,
  });

  Map<String, dynamic> toJson() => {
    'method': method,
    'amount': amount,
    'reference': reference,
    'metadata': metadata,
  };
}