import 'package:freezed_annotation/freezed_annotation.dart';

part 'order.freezed.dart';
part 'order.g.dart';

@freezed
abstract class Order with _$Order {
  const factory Order({
    required int id,
    required String uuid,
    required String orderNumber,
    int? userId,
    int? customerId,
    required String status, // pending, completed, cancelled, refunded, on_hold
    required double subtotal,
    required double discountTotal,
    required double taxTotal,
    required double total,
    required double paidAmount,
    required double changeAmount,
    required List<PaymentMethod> paymentMethods,
    String? notes,
    DateTime? completedAt,
    DateTime? syncedAt,
    required DateTime createdAt,
    required DateTime updatedAt,
    @Default([]) List<OrderItem> items,
    @Default([]) List<Payment> payments,
    Customer? customer,
    User? user,
    int? version,
    String? syncStatus,
  }) = _Order;

  factory Order.fromJson(Map<String, dynamic> json) => _$OrderFromJson(json);

  const Order._();

  bool get isCompleted => status == 'completed';
  bool get isPending => status == 'pending';
  bool get isCancelled => status == 'cancelled';
  bool get isRefunded => status == 'refunded';
  bool get isOnHold => status == 'on_hold';
  bool get isFinalized => isCompleted || isCancelled || isRefunded;

  int get totalItems => items.fold(0, (sum, item) => sum + item.quantity);
  int get uniqueItems => items.length;

  double get outstandingAmount => total - paidAmount;
  bool get isFullyPaid => paidAmount >= total;

  Order copyWith({
    int? id,
    String? uuid,
    String? orderNumber,
    int? userId,
    int? customerId,
    String? status,
    double? subtotal,
    double? discountTotal,
    double? taxTotal,
    double? total,
    double? paidAmount,
    double? changeAmount,
    List<PaymentMethod>? paymentMethods,
    String? notes,
    DateTime? completedAt,
    DateTime? syncedAt,
    DateTime? createdAt,
    DateTime? updatedAt,
    List<OrderItem>? items,
    List<Payment>? payments,
    Customer? customer,
    User? user,
    int? version,
    String? syncStatus,
  }) {
    return Order(
      id: id ?? this.id,
      uuid: uuid ?? this.uuid,
      orderNumber: orderNumber ?? this.orderNumber,
      userId: userId ?? this.userId,
      customerId: customerId ?? this.customerId,
      status: status ?? this.status,
      subtotal: subtotal ?? this.subtotal,
      discountTotal: discountTotal ?? this.discountTotal,
      taxTotal: taxTotal ?? this.taxTotal,
      total: total ?? this.total,
      paidAmount: paidAmount ?? this.paidAmount,
      changeAmount: changeAmount ?? this.changeAmount,
      paymentMethods: paymentMethods ?? this.paymentMethods,
      notes: notes ?? this.notes,
      completedAt: completedAt ?? this.completedAt,
      syncedAt: syncedAt ?? this.syncedAt,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      items: items ?? this.items,
      payments: payments ?? this.payments,
      customer: customer ?? this.customer,
      user: user ?? this.user,
      version: version ?? this.version,
      syncStatus: syncStatus ?? this.syncStatus,
    );
  }
}

@freezed
abstract class OrderItem with _$OrderItem {
  const factory OrderItem({
    required int id,
    required String uuid,
    required int orderId,
    required int productId,
    int? variantId,
    required int quantity,
    required double unitPrice,
    required double discount,
    required double taxRate,
    required double total,
    String? notes,
    required DateTime createdAt,
    Product? product,
    ProductVariant? variant,
    int? version,
    String? syncStatus,
  }) = _OrderItem;

  factory OrderItem.fromJson(Map<String, dynamic> json) => _$OrderItemFromJson(json);

  const OrderItem._();

  double get lineSubtotal => unitPrice * quantity;
  double get lineDiscount => discount * quantity;
  double get lineTax => (lineSubtotal - lineDiscount) * taxRate;
  double get lineTotal => lineSubtotal - lineDiscount + lineTax;

  OrderItem copyWith({
    int? id,
    String? uuid,
    int? orderId,
    int? productId,
    int? variantId,
    int? quantity,
    double? unitPrice,
    double? discount,
    double? taxRate,
    double? total,
    String? notes,
    DateTime? createdAt,
    Product? product,
    ProductVariant? variant,
    int? version,
    String? syncStatus,
  }) {
    return OrderItem(
      id: id ?? this.id,
      uuid: uuid ?? this.uuid,
      orderId: orderId ?? this.orderId,
      productId: productId ?? this.productId,
      variantId: variantId ?? this.variantId,
      quantity: quantity ?? this.quantity,
      unitPrice: unitPrice ?? this.unitPrice,
      discount: discount ?? this.discount,
      taxRate: taxRate ?? this.taxRate,
      total: total ?? this.total,
      notes: notes ?? this.notes,
      createdAt: createdAt ?? this.createdAt,
      product: product ?? this.product,
      variant: variant ?? this.variant,
      version: version ?? this.version,
      syncStatus: syncStatus ?? this.syncStatus,
    );
  }
}

@freezed
abstract class Payment with _$Payment {
  const factory Payment({
    required int id,
    required String uuid,
    required int orderId,
    required String method, // cash, card, gcash, maya, credit, split
    required double amount,
    String? reference,
    required String status, // pending, completed, failed, refunded
    Map<String, dynamic>? terminalData,
    required DateTime createdAt,
    int? version,
    String? syncStatus,
  }) = _Payment;

  factory Payment.fromJson(Map<String, dynamic> json) => _$PaymentFromJson(json);

  const Payment._();

  Payment copyWith({
    int? id,
    String? uuid,
    int? orderId,
    String? method,
    double? amount,
    String? reference,
    String? status,
    Map<String, dynamic>? terminalData,
    DateTime? createdAt,
    int? version,
    String? syncStatus,
  }) {
    return Payment(
      id: id ?? this.id,
      uuid: uuid ?? this.uuid,
      orderId: orderId ?? this.orderId,
      method: method ?? this.method,
      amount: amount ?? this.amount,
      reference: reference ?? this.reference,
      status: status ?? this.status,
      terminalData: terminalData ?? this.terminalData,
      createdAt: createdAt ?? this.createdAt,
      version: version ?? this.version,
      syncStatus: syncStatus ?? this.syncStatus,
    );
  }
}

@freezed
abstract class PaymentMethod with _$PaymentMethod {
  const factory PaymentMethod({
    required String method,
    required double amount,
    String? reference,
    Map<String, dynamic>? metadata,
  }) = _PaymentMethod;

  factory PaymentMethod.fromJson(Map<String, dynamic> json) => _$PaymentMethodFromJson(json);

  const PaymentMethod._();

  String get displayName => switch (method) {
    'cash' => 'Cash',
    'card' => 'Card',
    'gcash' => 'GCash',
    'maya' => 'Maya',
    'credit' => 'Store Credit',
    'split' => 'Split Payment',
    _ => method,
  };

  String get iconName => switch (method) {
    'cash' => 'payments',
    'card' => 'credit_card',
    'gcash' => 'phone_android',
    'maya' => 'account_balance_wallet',
    'credit' => 'card_giftcard',
    'split' => 'split',
    _ => 'payment',
  };
}

@freezed
abstract class SalesSummary with _$SalesSummary {
  const factory SalesSummary({
    required DateTime periodStart,
    required DateTime periodEnd,
    required double totalSales,
    required double totalDiscounts,
    required double totalTax,
    required double netSales,
    required int totalOrders,
    required int totalItems,
    required double averageOrderValue,
  }) = _SalesSummary;

  factory SalesSummary.fromJson(Map<String, dynamic> json) => _$SalesSummaryFromJson(json);
}

@freezed
abstract class TopProduct with _$TopProduct {
  const factory TopProduct({
    required int productId,
    required String name,
    required String sku,
    required int quantitySold,
    required double revenue,
  }) = _TopProduct;

  factory TopProduct.fromJson(Map<String, dynamic> json) => _$TopProductFromJson(json);
}

@freezed
abstract class HourlySales with _$HourlySales {
  const factory HourlySales({
    required int hour,
    required int orderCount,
    required double totalSales,
  }) = _HourlySales;

  factory HourlySales.fromJson(Map<String, dynamic> json) => _$HourlySalesFromJson(json);
}

@freezed
abstract class SalesSummaryReport with _$SalesSummaryReport {
  const factory SalesSummaryReport({
    required DateTime date,
    int? shiftNumber,
    required int totalOrders,
    required int totalItems,
    required double grossSales,
    required double totalDiscounts,
    required double totalTax,
    required double netSales,
    required List<PaymentMethodBreakdown> paymentBreakdown,
    required List<TopProduct> topProducts,
    required List<HourlySales> hourlySales,
  }) = _SalesSummaryReport;

  factory SalesSummaryReport.fromJson(Map<String, dynamic> json) => _$SalesSummaryReportFromJson(json);
}

@freezed
abstract class PaymentMethodBreakdown with _$PaymentMethodBreakdown {
  const factory PaymentMethodBreakdown({
    required String method,
    required double amount,
    required int count,
  }) = _PaymentMethodBreakdown;

  factory PaymentMethodBreakdown.fromJson(Map<String, dynamic> json) => _$PaymentMethodBreakdownFromJson(json);

  PaymentMethod get paymentMethod => PaymentMethod(
    method: method,
    amount: amount,
    reference: null,
  );
}