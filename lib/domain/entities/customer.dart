import 'package:freezed_annotation/freezed_annotation.dart';

part 'customer.freezed.dart';
part 'customer.g.dart';

@freezed
abstract class Customer with _$Customer {
  const factory Customer({
    required int id,
    required String uuid,
    required String code,
    required String name,
    String? phone,
    String? email,
    String? address,
    required int loyaltyPoints,
    required double creditLimit,
    required double balance,
    required String tier, // regular, silver, gold, vip
    Map<String, dynamic>? metadata,
    required bool isActive,
    required DateTime createdAt,
    required DateTime updatedAt,
    @Default([]) List<CustomerTransaction> transactions,
    int? version,
    String? syncStatus,
  }) = _Customer;

  factory Customer.fromJson(Map<String, dynamic> json) => _$CustomerFromJson(json);

  const Customer._();

  bool get hasCredit => creditLimit > 0;
  bool get isOverCreditLimit => hasCredit && balance > creditLimit;
  double get availableCredit => hasCredit ? creditLimit - balance : 0;

  String get displayTier => switch (tier) {
    'vip' => 'VIP',
    'gold' => 'Gold',
    'silver' => 'Silver',
    _ => 'Regular',
  };

  Color get tierColor => switch (tier) {
    'vip' => const Color(0xFF7C3AED), // Purple
    'gold' => const Color(0xFFF59E0B), // Amber
    'silver' => const Color(0xFF9CA3AF), // Gray
    _ => const Color(0xFF6B7280), // Cool Gray
  };

  Customer copyWith({
    int? id,
    String? uuid,
    String? code,
    String? name,
    String? phone,
    String? email,
    String? address,
    int? loyaltyPoints,
    double? creditLimit,
    double? balance,
    String? tier,
    Map<String, dynamic>? metadata,
    bool? isActive,
    DateTime? createdAt,
    DateTime? updatedAt,
    List<CustomerTransaction>? transactions,
    int? version,
    String? syncStatus,
  }) {
    return Customer(
      id: id ?? this.id,
      uuid: uuid ?? this.uuid,
      code: code ?? this.code,
      name: name ?? this.name,
      phone: phone ?? this.phone,
      email: email ?? this.email,
      address: address ?? this.address,
      loyaltyPoints: loyaltyPoints ?? this.loyaltyPoints,
      creditLimit: creditLimit ?? this.creditLimit,
      balance: balance ?? this.balance,
      tier: tier ?? this.tier,
      metadata: metadata ?? this.metadata,
      isActive: isActive ?? this.isActive,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      transactions: transactions ?? this.transactions,
      version: version ?? this.version,
      syncStatus: syncStatus ?? this.syncStatus,
    );
  }
}

@freezed
abstract class CustomerTransaction with _$CustomerTransaction {
  const factory CustomerTransaction({
    required int id,
    required String uuid,
    required int customerId,
    required String type, // loyalty_earned, loyalty_redeemed, credit_charge, credit_payment, adjustment
    required double amount,
    required double balanceAfter,
    String? referenceId,
    String? notes,
    int? userId,
    required DateTime createdAt,
    int? version,
    String? syncStatus,
  }) = _CustomerTransaction;

  factory CustomerTransaction.fromJson(Map<String, dynamic> json) => _$CustomerTransactionFromJson(json);

  const CustomerTransaction._();

  bool get isPositive => amount > 0;
  String get typeDisplay => switch (type) {
    'loyalty_earned' => 'Points Earned',
    'loyalty_redeemed' => 'Points Redeemed',
    'credit_charge' => 'Credit Charge',
    'credit_payment' => 'Credit Payment',
    'adjustment' => 'Adjustment',
    _ => type,
  };

  CustomerTransaction copyWith({
    int? id,
    String? uuid,
    int? customerId,
    String? type,
    double? amount,
    double? balanceAfter,
    String? referenceId,
    String? notes,
    int? userId,
    DateTime? createdAt,
    int? version,
    String? syncStatus,
  }) {
    return CustomerTransaction(
      id: id ?? this.id,
      uuid: uuid ?? this.uuid,
      customerId: customerId ?? this.customerId,
      type: type ?? this.type,
      amount: amount ?? this.amount,
      balanceAfter: balanceAfter ?? this.balanceAfter,
      referenceId: referenceId ?? this.referenceId,
      notes: notes ?? this.notes,
      userId: userId ?? this.userId,
      createdAt: createdAt ?? this.createdAt,
      version: version ?? this.version,
      syncStatus: syncStatus ?? this.syncStatus,
    );
  }
}

@freezed
abstract class User with _$User {
  const factory User({
    required int id,
    required String uuid,
    String? email,
    String? phone,
    required String name,
    required String role, // admin, manager, cashier, staff
    String? pinHash,
    String? avatarUrl,
    required bool isActive,
    required DateTime createdAt,
    required DateTime updatedAt,
    DateTime? lastLoginAt,
    Map<String, dynamic>? permissions,
    int? version,
    String? syncStatus,
  }) = _User;

  factory User.fromJson(Map<String, dynamic> json) => _$UserFromJson(json);

  const User._();

  bool get isAdmin => role == 'admin';
  bool get isManager => role == 'manager';
  bool get hasPin => pinHash != null && pinHash!.isNotEmpty;

  bool hasPermission(String permission) {
    if (permissions == null) return false;
    if (isAdmin) return true;
    return permissions![permission] == true;
  }

  User copyWith({
    int? id,
    String? uuid,
    String? email,
    String? phone,
    String? name,
    String? role,
    String? pinHash,
    String? avatarUrl,
    bool? isActive,
    DateTime? createdAt,
    DateTime? updatedAt,
    DateTime? lastLoginAt,
    Map<String, dynamic>? permissions,
    int? version,
    String? syncStatus,
  }) {
    return User(
      id: id ?? this.id,
      uuid: uuid ?? this.uuid,
      email: email ?? this.email,
      phone: phone ?? this.phone,
      name: name ?? this.name,
      role: role ?? this.role,
      pinHash: pinHash ?? this.pinHash,
      avatarUrl: avatarUrl ?? this.avatarUrl,
      isActive: isActive ?? this.isActive,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      lastLoginAt: lastLoginAt ?? this.lastLoginAt,
      permissions: permissions ?? this.permissions,
      version: version ?? this.version,
      syncStatus: syncStatus ?? this.syncStatus,
    );
  }
}

@freezed
abstract class Register with _$Register {
  const factory Register({
    required int id,
    required String uuid,
    required String name,
    int? locationId,
    String? printerId,
    String? displayId,
    required bool isActive,
    required DateTime createdAt,
  }) = _Register;

  factory Register.fromJson(Map<String, dynamic> json) => _$RegisterFromJson(json);
}

@freezed
abstract class Shift with _$Shift {
  const factory Shift({
    required int id,
    required String uuid,
    required int registerId,
    required int userId,
    required double openingCash,
    double? closingCash,
    double? expectedCash,
    required String status, // open, closed, reconciling
    required DateTime openedAt,
    DateTime? closedAt,
    User? user,
    Register? register,
    int? version,
    String? syncStatus,
  }) = _Shift;

  factory Shift.fromJson(Map<String, dynamic> json) => _$ShiftFromJson(json);

  const Shift._();

  bool get isOpen => status == 'open';
  bool get isClosed => status == 'closed';
  double get variance => (closingCash ?? 0) - (expectedCash ?? 0);
  bool get isBalanced => variance.abs() < 0.01;

  Shift copyWith({
    int? id,
    String? uuid,
    int? registerId,
    int? userId,
    double? openingCash,
    double? closingCash,
    double? expectedCash,
    String? status,
    DateTime? openedAt,
    DateTime? closedAt,
    User? user,
    Register? register,
    int? version,
    String? syncStatus,
  }) {
    return Shift(
      id: id ?? this.id,
      uuid: uuid ?? this.uuid,
      registerId: registerId ?? this.registerId,
      userId: userId ?? this.userId,
      openingCash: openingCash ?? this.openingCash,
      closingCash: closingCash ?? this.closingCash,
      expectedCash: expectedCash ?? this.expectedCash,
      status: status ?? this.status,
      openedAt: openedAt ?? this.openedAt,
      closedAt: closedAt ?? this.closedAt,
      user: user ?? this.user,
      register: register ?? this.register,
      version: version ?? this.version,
      syncStatus: syncStatus ?? this.syncStatus,
    );
  }
}