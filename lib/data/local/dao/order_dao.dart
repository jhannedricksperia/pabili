import 'package:drift/drift.dart'
import '../database/app_database.dart';

part 'order_dao.g.dart';

@DriftAccessor(tables: [Orders, OrderItems, Payments, Customers, Users, StockMovements, StockLevels, Products, ProductVariants])
class OrderDao extends DatabaseAccessor<AppDatabase> with _$OrderDaoMixin {
  OrderDao(super.db);

  // ===========================================================================
  // ORDERS
  // ===========================================================================

  Future<List<Order>> getRecentOrders({int limit = 50, int? offset}) {
    return (select(orders)
      ..orderBy([(o) => OrderingTerm.desc(o.createdAt)])
      ..limit(limit, offset: offset))
      .get();
  }

  Stream<List<Order>> watchRecentOrders({int limit = 50}) {
    return (select(orders)
      ..orderBy([(o) => OrderingTerm.desc(o.createdAt)])
      ..limit(limit))
      .watch();
  }

  Future<Order?> getOrderById(int id) {
    return (select(orders)..where((o) => o.id.equals(id))).getSingleOrNull();
  }

  Future<Order?> getOrderByUuid(String uuid) {
    return (select(orders)..where((o) => o.uuid.equals(uuid))).getSingleOrNull();
  }

  Future<Order?> getOrderByNumber(String orderNumber) {
    return (select(orders)..where((o) => o.orderNumber.equals(orderNumber))).getSingleOrNull();
  }

  Future<List<Order>> getOrdersByDateRange(DateTime start, DateTime end, {int? limit}) {
    return (select(orders)
      ..where((o) => o.createdAt.isBetweenValues(start, end))
      ..orderBy([(o) => OrderingTerm.desc(o.createdAt)])
      ..limit(limit ?? 100))
      .get();
  }

  Future<List<Order>> getOrdersByStatus(String status, {int? limit}) {
    return (select(orders)
      ..where((o) => o.status.equals(status))
      ..orderBy([(o) => OrderingTerm.desc(o.createdAt)])
      ..limit(limit ?? 100))
      .get();
  }

  Future<List<Order>> getOrdersByUser(int userId, {int? limit}) {
    return (select(orders)
      ..where((o) => o.userId.equals(userId))
      ..orderBy([(o) => OrderingTerm.desc(o.createdAt)])
      ..limit(limit ?? 100))
      .get();
  }

  Future<List<Order>> getOrdersByCustomer(int customerId, {int? limit}) {
    return (select(orders)
      ..where((o) => o.customerId.equals(customerId))
      ..orderBy([(o) => OrderingTerm.desc(o.createdAt)])
      ..limit(limit ?? 100))
      .get();
  }

  Future<List<Order>> getPendingSyncOrders({int limit = 100}) {
    return (select(orders)
      ..where((o) => o.syncStatus.equals('pending') | o.syncStatus.equals('failed'))
      ..orderBy([(o) => OrderingTerm.asc(o.createdAt)])
      ..limit(limit))
      .get();
  }

  Future<int> insertOrder(OrdersCompanion order) {
    return into(orders).insert(order);
  }

  Future<bool> updateOrder(OrdersCompanion order) {
    return update(orders).replace(order);
  }

  Future<int> updateOrderStatus(int id, String status, {DateTime? completedAt}) {
    return (update(orders)..where((o) => o.id.equals(id))).write(OrdersCompanion(
      status: Value(status),
      completedAt: completedAt != null ? Value(completedAt) : const Value.absent(),
      updatedAt: Value(DateTime.now()),
      syncStatus: const Value('pending'),
      version: orders.version.plus(1),
    ));
  }

  Future<int> markOrderSynced(int id, DateTime syncedAt) {
    return (update(orders)..where((o) => o.id.equals(id))).write(OrdersCompanion(
      syncedAt: Value(syncedAt),
      syncStatus: const Value('synced'),
      version: orders.version.plus(1),
    ));
  }

  Future<int> markOrderSyncFailed(int id, String error) {
    return (update(orders)..where((o) => o.id.equals(id))).write(OrdersCompanion(
      syncStatus: const Value('failed'),
      version: orders.version.plus(1),
    ));
  }

  // ===========================================================================
  // ORDER ITEMS
  // ===========================================================================

  Future<List<OrderItem>> getOrderItems(int orderId) {
    return (select(orderItems)
      ..where((i) => i.orderId.equals(orderId))
      ..orderBy([(i) => OrderingTerm.asc(i.createdAt)]))
      .get();
  }

  Future<int> insertOrderItem(OrderItemsCompanion item) {
    return into(orderItems).insert(item);
  }

  Future<void> insertOrderItems(List<OrderItemsCompanion> items) {
    return batch((batch) {
      batch.insertAll(orderItems, items);
    });
  }

  // ===========================================================================
  // PAYMENTS
  // ===========================================================================

  Future<List<Payment>> getPaymentsForOrder(int orderId) {
    return (select(payments)
      ..where((p) => p.orderId.equals(orderId))
      ..orderBy([(p) => OrderingTerm.asc(p.createdAt)]))
      .get();
  }

  Future<int> insertPayment(PaymentsCompanion payment) {
    return into(payments).insert(payment);
  }

  Future<void> insertPayments(List<PaymentsCompanion> paymentsList) {
    return batch((batch) {
      batch.insertAll(payments, paymentsList);
    });
  }

  // ===========================================================================
  // COMPLETE ORDER OPERATIONS
  // ===========================================================================

  Future<OrderWithDetails?> getOrderWithDetails(int orderId) {
    return transaction(() async {
      final order = await getOrderById(orderId);
      if (order == null) return null;

      final items = await getOrderItems(orderId);
      final payments = await getPaymentsForOrder(orderId);
      Customer? customer;
      if (order.customerId != null) {
        customer = await db.customerDao.getCustomerById(order.customerId!);
      }
      User? user;
      if (order.userId != null) {
        user = await db.userDao.getUserById(order.userId!);
      }

      return OrderWithDetails(
        order: order,
        items: items,
        payments: payments,
        customer: customer,
        user: user,
      );
    });
  }

  Future<int> createCompleteOrder({
    required OrdersCompanion order,
    required List<OrderItemsCompanion> items,
    required List<PaymentsCompanion> payments,
  }) {
    return transaction(() async {
      final orderId = await insertOrder(order);
      final itemsWithOrderId = items.map((item) => item.copyWith(orderId: Value(orderId))).toList();
      await insertOrderItems(itemsWithOrderId);
      final paymentsWithOrderId = payments.map((p) => p.copyWith(orderId: Value(orderId))).toList();
      await insertPayments(paymentsWithOrderId);

      // Update stock levels
      for (final item in items) {
        await db.productDao.adjustStock(
          item.productId.value,
          -item.quantity.value,
          variantId: item.variantId.valueOrNull,
        );

        // Record stock movement
        await db.stockMovementDao.recordMovement(StockMovementsCompanion.insert(
          uuid: const Uuid().v4(),
          productId: item.productId.value,
          variantId: item.variantId.valueOrNull,
          type: 'out',
          quantity: item.quantity.value,
          previousQuantity: 0, // Will be calculated
          newQuantity: 0, // Will be calculated
          reason: 'Sale',
          referenceId: Value(order.orderNumber.value),
          userId: order.userId.valueOrNull,
        ));
      }

      return orderId;
    });
  }

  // ===========================================================================
  // REPORTS / ANALYTICS
  // ===========================================================================

  Future<SalesSummary> getSalesSummary(DateTime start, DateTime end) {
    return transaction(() async {
      final ordersInRange = await getOrdersByDateRange(start, end);

      double totalSales = 0;
      double totalDiscounts = 0;
      double totalTax = 0;
      int totalOrders = ordersInRange.length;
      int totalItems = 0;

      for (final order in ordersInRange) {
        if (order.status == 'completed' || order.status == 'refunded') {
          totalSales += order.total;
          totalDiscounts += order.discountTotal;
          totalTax += order.taxTotal;
        }
      }

      // Get item count
      final itemCounts = await customSelect(
        'SELECT SUM(quantity) as total FROM order_items WHERE order_id IN '
        '(SELECT id FROM orders WHERE created_at BETWEEN ? AND ? AND status IN (?, ?))',
        variables: [Variable(start), Variable(end), Variable('completed'), Variable('refunded')],
      ).getSingle();
      totalItems = itemCounts.read<int>('total') ?? 0;

      return SalesSummary(
        periodStart: start,
        periodEnd: end,
        totalSales: totalSales,
        totalDiscounts: totalDiscounts,
        totalTax: totalTax,
        netSales: totalSales - totalDiscounts,
        totalOrders: totalOrders,
        totalItems: totalItems,
        averageOrderValue: totalOrders > 0 ? totalSales / totalOrders : 0,
      );
    });
  }

  Future<List<TopProduct>> getTopProducts(DateTime start, DateTime end, {int limit = 10}) {
    return customSelect(
      '''
      SELECT p.id, p.name, p.sku, SUM(oi.quantity) as total_qty, SUM(oi.total) as total_revenue
      FROM order_items oi
      JOIN orders o ON oi.order_id = o.id
      JOIN products p ON oi.product_id = p.id
      WHERE o.created_at BETWEEN ? AND ?
      AND o.status IN ('completed', 'refunded')
      GROUP BY p.id, p.name, p.sku
      ORDER BY total_qty DESC
      LIMIT ?
      ''',
      variables: [Variable(start), Variable(end), Variable(limit)],
    ).map((row) => TopProduct(
      productId: row.read<int>('id'),
      name: row.read<String>('name'),
      sku: row.read<String>('sku'),
      quantitySold: row.read<int>('total_qty'),
      revenue: row.read<double>('total_revenue'),
    )).get();
  }

  Future<Map<String, double>> getSalesByPaymentMethod(DateTime start, DateTime end) {
    return customSelect(
      '''
      SELECT method, SUM(amount) as total
      FROM payments p
      JOIN orders o ON p.order_id = o.id
      WHERE o.created_at BETWEEN ? AND ?
      AND o.status IN ('completed', 'refunded')
      GROUP BY method
      ''',
      variables: [Variable(start), Variable(end)],
    ).map((row) => MapEntry(row.read<String>('method'), row.read<double>('total'))).get()
      .then((entries) => Map.fromEntries(entries));
  }

  Future<List<HourlySales>> getHourlySales(DateTime date) {
    final start = DateTime(date.year, date.month, date.day);
    final end = start.add(const Duration(days: 1));

    return customSelect(
      '''
      SELECT CAST(strftime('%H', created_at) AS INTEGER) as hour,
             COUNT(*) as order_count,
             SUM(total) as total_sales
      FROM orders
      WHERE created_at BETWEEN ? AND ?
      AND status IN ('completed', 'refunded')
      GROUP BY hour
      ORDER BY hour
      ''',
      variables: [Variable(start), Variable(end)],
    ).map((row) => HourlySales(
      hour: row.read<int>('hour'),
      orderCount: row.read<int>('order_count'),
      totalSales: row.read<double>('total_sales'),
    )).get();
  }
}

// ===========================================================================
// RESULT CLASSES
// ===========================================================================

class OrderWithDetails {
  final Order order;
  final List<OrderItem> items;
  final List<Payment> payments;
  final Customer? customer;
  final User? user;

  OrderWithDetails({
    required this.order,
    required this.items,
    required this.payments,
    this.customer,
    this.user,
  });
}

class SalesSummary {
  final DateTime periodStart;
  final DateTime periodEnd;
  final double totalSales;
  final double totalDiscounts;
  final double totalTax;
  final double netSales;
  final int totalOrders;
  final int totalItems;
  final double averageOrderValue;

  SalesSummary({
    required this.periodStart,
    required this.periodEnd,
    required this.totalSales,
    required this.totalDiscounts,
    required this.totalTax,
    required this.netSales,
    required this.totalOrders,
    required this.totalItems,
    required this.averageOrderValue,
  });
}

class TopProduct {
  final int productId;
  final String name;
  final String sku;
  final int quantitySold;
  final double revenue;

  TopProduct({
    required this.productId,
    required this.name,
    required this.sku,
    required this.quantitySold,
    required this.revenue,
  });
}

class HourlySales {
  final int hour;
  final int orderCount;
  final double totalSales;

  HourlySales({
    required this.hour,
    required this.orderCount,
    required this.totalSales,
  });
}