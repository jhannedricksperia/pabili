import 'package:drift/drift.dart';
import '../database/app_database.dart';

part 'customer_dao.g.dart';

@DriftAccessor(tables: [Customers, CustomerTransactions, Users])
class CustomerDao extends DatabaseAccessor<AppDatabase> with _$CustomerDaoMixin {
  CustomerDao(super.db);

  // ===========================================================================
  // CUSTOMERS
  // ===========================================================================

  Future<List<Customer>> getAllCustomers({bool activeOnly = true}) {
    final query = select(customers);
    if (activeOnly) {
      query.where((c) => c.isActive.equals(true));
    }
    query.orderBy([(c) => OrderingTerm.asc(c.name)]);
    return query.get();
  }

  Stream<List<Customer>> watchAllCustomers({bool activeOnly = true}) {
    final query = select(customers);
    if (activeOnly) {
      query.where((c) => c.isActive.equals(true));
    }
    query.orderBy([(c) => OrderingTerm.asc(c.name)]);
    return query.watch();
  }

  Future<Customer?> getCustomerById(int id) {
    return (select(customers)..where((c) => c.id.equals(id))).getSingleOrNull();
  }

  Future<Customer?> getCustomerByUuid(String uuid) {
    return (select(customers)..where((c) => c.uuid.equals(uuid))).getSingleOrNull();
  }

  Future<Customer?> getCustomerByCode(String code) {
    return (select(customers)..where((c) => c.code.equals(code))).getSingleOrNull();
  }

  Future<Customer?> getCustomerByPhone(String phone) {
    return (select(customers)..where((c) => c.phone.equals(phone))).getSingleOrNull();
  }

  Future<Customer?> getCustomerByEmail(String email) {
    return (select(customers)..where((c) => c.email.equals(email))).getSingleOrNull();
  }

  Future<List<Customer>> searchCustomers(String query, {int limit = 20}) {
    final searchTerm = '%$query%';
    return (select(customers)
      ..where((c) =>
        c.isActive.equals(true) &
        (c.name.like(searchTerm) |
         c.code.like(searchTerm) |
         c.phone.like(searchTerm) |
         c.email.like(searchTerm)))
      ..orderBy([(c) => OrderingTerm.asc(c.name)])
      ..limit(limit))
      .get();
  }

  Future<int> insertCustomer(CustomersCompanion customer) {
    return into(customers).insert(customer);
  }

  Future<bool> updateCustomer(CustomersCompanion customer) {
    return update(customers).replace(customer);
  }

  Future<int> deleteCustomer(int id) {
    return (delete(customers)..where((c) => c.id.equals(id))).go();
  }

  // Bulk for sync
  Future<void> upsertCustomers(List<CustomersCompanion> customersList) {
    return batch((batch) {
      batch.insertAllOnConflictUpdate(customers, customersList);
    });
  }

  // ===========================================================================
  // CUSTOMER TRANSACTIONS
  // ===========================================================================

  Future<List<CustomerTransaction>> getTransactionsForCustomer(int customerId, {int? limit}) {
    return (select(customerTransactions)
      ..where((t) => t.customerId.equals(customerId))
      ..orderBy([(t) => OrderingTerm.desc(t.createdAt)])
      ..limit(limit ?? 50))
      .get();
  }

  Future<int> insertTransaction(CustomerTransactionsCompanion transaction) {
    return into(customerTransactions).insert(transaction);
  }

  Future<void> addLoyaltyPoints(int customerId, int points, {
    required String referenceId,
    String? notes,
    int? userId,
  }) {
    return transaction(() async {
      final customer = await getCustomerById(customerId);
      if (customer == null) throw ArgumentError('Customer not found');

      final newPoints = customer.loyaltyPoints + points;
      await update(customers).replace(customer.copyWith(loyaltyPoints: newPoints, updatedAt: DateTime.now()));

      await insertTransaction(CustomerTransactionsCompanion.insert(
        uuid: const Uuid().v4(),
        customerId: customerId,
        type: 'loyalty_earned',
        amount: points.toDouble(),
        balanceAfter: newPoints.toDouble(),
        referenceId: Value(referenceId),
        notes: notes != null ? Value(notes) : const Value.absent(),
        userId: userId != null ? Value(userId) : const Value.absent(),
      ));
    });
  }

  Future<void> redeemLoyaltyPoints(int customerId, int points, {
    required String referenceId,
    String? notes,
    int? userId,
  }) {
    return transaction(() async {
      final customer = await getCustomerById(customerId);
      if (customer == null) throw ArgumentError('Customer not found');
      if (customer.loyaltyPoints < points) {
        throw ArgumentError('Insufficient loyalty points');
      }

      final newPoints = customer.loyaltyPoints - points;
      await update(customers).replace(customer.copyWith(loyaltyPoints: newPoints, updatedAt: DateTime.now()));

      await insertTransaction(CustomerTransactionsCompanion.insert(
        uuid: const Uuid().v4(),
        customerId: customerId,
        type: 'loyalty_redeemed',
        amount: -points.toDouble(),
        balanceAfter: newPoints.toDouble(),
        referenceId: Value(referenceId),
        notes: notes != null ? Value(notes) : const Value.absent(),
        userId: userId != null ? Value(userId) : const Value.absent(),
      ));
    });
  }

  Future<void> adjustCredit(int customerId, double amount, {
    required String type, // credit_charge, credit_payment, adjustment
    required String referenceId,
    String? notes,
    int? userId,
  }) {
    return transaction(() async {
      final customer = await getCustomerById(customerId);
      if (customer == null) throw ArgumentError('Customer not found');

      double newBalance;
      if (type == 'credit_payment') {
        newBalance = customer.balance - amount.abs();
      } else if (type == 'credit_charge') {
        newBalance = customer.balance + amount.abs();
        if (customer.creditLimit > 0 && newBalance > customer.creditLimit) {
          throw ArgumentError('Credit limit exceeded');
        }
      } else {
        newBalance = customer.balance + amount;
      }

      await update(customers).replace(customer.copyWith(balance: newBalance, updatedAt: DateTime.now()));

      await insertTransaction(CustomerTransactionsCompanion.insert(
        uuid: const Uuid().v4(),
        customerId: customerId,
        type: type,
        amount: amount,
        balanceAfter: newBalance,
        referenceId: Value(referenceId),
        notes: notes != null ? Value(notes) : const Value.absent(),
        userId: userId != null ? Value(userId) : const Value.absent(),
      ));
    });
  }

  // ===========================================================================
  // TIER MANAGEMENT
  // ===========================================================================

  Future<void> updateTier(int customerId) {
    return transaction(() async {
      final customer = await getCustomerById(customerId);
      if (customer == null) return;

      String newTier;
      if (customer.loyaltyPoints >= 10000) {
        newTier = 'vip';
      } else if (customer.loyaltyPoints >= 5000) {
        newTier = 'gold';
      } else if (customer.loyaltyPoints >= 1000) {
        newTier = 'silver';
      } else {
        newTier = 'regular';
      }

      if (newTier != customer.tier) {
        await update(customers).replace(customer.copyWith(tier: newTier, updatedAt: DateTime.now()));
      }
    });
  }

  Future<Map<String, int>> getCustomerCountsByTier() {
    return customSelect(
      'SELECT tier, COUNT(*) as count FROM customers WHERE is_active = 1 GROUP BY tier',
    ).map((row) => MapEntry(row.read<String>('tier'), row.read<int>('count'))).get()
      .then((entries) => Map.fromEntries(entries));
  }
}