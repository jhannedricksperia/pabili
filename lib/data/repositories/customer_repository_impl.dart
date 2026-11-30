import 'package:drift/drift.dart';
import 'package:pabili/data/local/database/app_database.dart';
import 'package:pabili/data/local/dao/customer_dao.dart';
import 'package:pabili/data/remote/supabase/supabase_service.dart';
import 'package:pabili/data/sync/sync_service.dart';
import 'package:pabili/domain/entities/customer.dart';
import 'package:pabili/domain/repositories/customer_repository.dart';
import 'package:pabili/domain/value_objects/result.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'customer_repository_impl.g.dart';

@riverpod
CustomerRepository customerRepository(CustomerRepositoryRef ref) {
  return CustomerRepositoryImpl(
    database: ref.watch(appDatabaseProvider),
    supabaseService: ref.watch(supabaseServiceProvider),
    syncService: ref.watch(syncServiceProvider),
  );
}

class CustomerRepositoryImpl implements CustomerRepository {
  final AppDatabase _database;
  final SupabaseService _supabaseService;
  final SyncService _syncService;

  CustomerRepositoryImpl({
    required AppDatabase database,
    required SupabaseService supabaseService,
    required SyncService syncService,
  })  : _database = database,
        _supabaseService = supabaseService,
        _syncService = syncService;

  CustomerDao get _customerDao => _database.customerDao;

  @override
  Future<Result<List<Customer>>> getCustomers({
    String? search,
    CustomerTier? tier,
    bool? hasCredit,
    int? limit,
    int? offset,
  }) async {
    try {
      final customers = await _customerDao.getCustomers(
        search: search,
        tier: tier,
        hasCredit: hasCredit,
        limit: limit,
        offset: offset,
      );
      return Success(customers);
    } catch (e, stackTrace) {
      return Failure(AppException.databaseError('Failed to get customers', e, stackTrace));
    }
  }

  @override
  Future<Result<Customer?>> getCustomerById(String id) async {
    try {
      final customer = await _customerDao.getCustomerById(id);
      return Success(customer);
    } catch (e, stackTrace) {
      return Failure(AppException.databaseError('Failed to get customer by ID', e, stackTrace));
    }
  }

  @override
  Future<Result<Customer?>> getCustomerByPhone(String phone) async {
    try {
      final customer = await _customerDao.getCustomerByPhone(phone);
      return Success(customer);
    } catch (e, stackTrace) {
      return Failure(AppException.databaseError('Failed to get customer by phone', e, stackTrace));
    }
  }

  @override
  Future<Result<Customer?>> getCustomerByEmail(String email) async {
    try {
      final customer = await _customerDao.getCustomerByEmail(email);
      return Success(customer);
    } catch (e, stackTrace) {
      return Failure(AppException.databaseError('Failed to get customer by email', e, stackTrace));
    }
  }

  @override
  Future<Result<Customer>> createCustomer(Customer customer) async {
    try {
      await _customerDao.insertCustomer(customer);

      // Queue for sync
      await _syncService.queueOperation(
        tableName: 'customers',
        operation: SyncOperation.insert,
        recordId: customer.id,
        payload: customer.toSupabaseJson(),
      );

      return Success(customer);
    } catch (e, stackTrace) {
      return Failure(AppException.databaseError('Failed to create customer', e, stackTrace));
    }
  }

  @override
  Future<Result<Customer>> updateCustomer(Customer customer) async {
    try {
      await _customerDao.updateCustomer(customer);

      // Queue for sync
      await _syncService.queueOperation(
        tableName: 'customers',
        operation: SyncOperation.update,
        recordId: customer.id,
        payload: customer.toSupabaseJson(),
      );

      return Success(customer);
    } catch (e, stackTrace) {
      return Failure(AppException.databaseError('Failed to update customer', e, stackTrace));
    }
  }

  @override
  Future<Result<void>> deleteCustomer(String id) async {
    try {
      await _customerDao.deleteCustomer(id);

      // Queue for sync
      await _syncService.queueOperation(
        tableName: 'customers',
        operation: SyncOperation.delete,
        recordId: id,
        payload: {'id': id},
      );

      return const Success(null);
    } catch (e, stackTrace) {
      return Failure(AppException.databaseError('Failed to delete customer', e, stackTrace));
    }
  }

  @override
  Future<Result<void>> addLoyaltyPoints(String customerId, int points, {String? description}) async {
    try {
      final customerResult = await getCustomerById(customerId);
      if (customerResult.isFailure) return customerResult.map((_) => null);

      final customer = customerResult.value!;
      final updatedCustomer = customer.copyWith(
        loyaltyPoints: customer.loyaltyPoints + points,
        updatedAt: DateTime.now(),
      );

      final updateResult = await updateCustomer(updatedCustomer);
      if (updateResult.isFailure) return updateResult.map((_) => null);

      // Record transaction
      final transaction = CustomerTransaction(
        id: _generateId(),
        customerId: customerId,
        type: CustomerTransactionType.loyaltyEarned,
        amount: 0,
        points: points,
        description: description ?? 'Loyalty points earned',
        createdAt: DateTime.now(),
      );

      await _customerDao.insertTransaction(transaction);
      await _syncService.queueOperation(
        tableName: 'customer_transactions',
        operation: SyncOperation.insert,
        recordId: transaction.id,
        payload: transaction.toSupabaseJson(),
      );

      return const Success(null);
    } catch (e, stackTrace) {
      return Failure(AppException.databaseError('Failed to add loyalty points', e, stackTrace));
    }
  }

  @override
  Future<Result<void>> redeemLoyaltyPoints(String customerId, int points, {String? description}) async {
    try {
      final customerResult = await getCustomerById(customerId);
      if (customerResult.isFailure) return customerResult.map((_) => null);

      final customer = customerResult.value!;
      if (customer.loyaltyPoints < points) {
        return Failure(AppException.validationError('Insufficient loyalty points'));
      }

      final updatedCustomer = customer.copyWith(
        loyaltyPoints: customer.loyaltyPoints - points,
        updatedAt: DateTime.now(),
      );

      final updateResult = await updateCustomer(updatedCustomer);
      if (updateResult.isFailure) return updateResult.map((_) => null);

      // Record transaction
      final transaction = CustomerTransaction(
        id: _generateId(),
        customerId: customerId,
        type: CustomerTransactionType.loyaltyRedeemed,
        amount: 0,
        points: -points,
        description: description ?? 'Loyalty points redeemed',
        createdAt: DateTime.now(),
      );

      await _customerDao.insertTransaction(transaction);
      await _syncService.queueOperation(
        tableName: 'customer_transactions',
        operation: SyncOperation.insert,
        recordId: transaction.id,
        payload: transaction.toSupabaseJson(),
      );

      return const Success(null);
    } catch (e, stackTrace) {
      return Failure(AppException.databaseError('Failed to redeem loyalty points', e, stackTrace));
    }
  }

  @override
  Future<Result<void>> addStoreCredit(String customerId, double amount, {String? description}) async {
    try {
      final customerResult = await getCustomerById(customerId);
      if (customerResult.isFailure) return customerResult.map((_) => null);

      final customer = customerResult.value!;
      final updatedCustomer = customer.copyWith(
        storeCredit: customer.storeCredit + amount,
        updatedAt: DateTime.now(),
      );

      final updateResult = await updateCustomer(updatedCustomer);
      if (updateResult.isFailure) return updateResult.map((_) => null);

      // Record transaction
      final transaction = CustomerTransaction(
        id: _generateId(),
        customerId: customerId,
        type: CustomerTransactionType.creditAdded,
        amount: amount,
        points: 0,
        description: description ?? 'Store credit added',
        createdAt: DateTime.now(),
      );

      await _customerDao.insertTransaction(transaction);
      await _syncService.queueOperation(
        tableName: 'customer_transactions',
        operation: SyncOperation.insert,
        recordId: transaction.id,
        payload: transaction.toSupabaseJson(),
      );

      return const Success(null);
    } catch (e, stackTrace) {
      return Failure(AppException.databaseError('Failed to add store credit', e, stackTrace));
    }
  }

  @override
  Future<Result<void>> useStoreCredit(String customerId, double amount, {String? description}) async {
    try {
      final customerResult = await getCustomerById(customerId);
      if (customerResult.isFailure) return customerResult.map((_) => null);

      final customer = customerResult.value!;
      if (customer.storeCredit < amount) {
        return Failure(AppException.validationError('Insufficient store credit'));
      }

      final updatedCustomer = customer.copyWith(
        storeCredit: customer.storeCredit - amount,
        updatedAt: DateTime.now(),
      );

      final updateResult = await updateCustomer(updatedCustomer);
      if (updateResult.isFailure) return updateResult.map((_) => null);

      // Record transaction
      final transaction = CustomerTransaction(
        id: _generateId(),
        customerId: customerId,
        type: CustomerTransactionType.creditUsed,
        amount: -amount,
        points: 0,
        description: description ?? 'Store credit used',
        createdAt: DateTime.now(),
      );

      await _customerDao.insertTransaction(transaction);
      await _syncService.queueOperation(
        tableName: 'customer_transactions',
        operation: SyncOperation.insert,
        recordId: transaction.id,
        payload: transaction.toSupabaseJson(),
      );

      return const Success(null);
    } catch (e, stackTrace) {
      return Failure(AppException.databaseError('Failed to use store credit', e, stackTrace));
    }
  }

  @override
  Future<Result<List<CustomerTransaction>>> getCustomerTransactions(
    String customerId, {
    int? limit,
    int? offset,
  }) async {
    try {
      final transactions = await _customerDao.getCustomerTransactions(
        customerId,
        limit: limit,
        offset: offset,
      );
      return Success(transactions);
    } catch (e, stackTrace) {
      return Failure(AppException.databaseError('Failed to get customer transactions', e, stackTrace));
    }
  }

  @override
  Future<Result<List<Customer>>> getCustomersWithLowCredit({double threshold = 0}) async {
    try {
      final customers = await _customerDao.getCustomersWithLowCredit(threshold: threshold);
      return Success(customers);
    } catch (e, stackTrace) {
      return Failure(AppException.databaseError('Failed to get customers with low credit', e, stackTrace));
    }
  }

  @override
  Future<Result<List<Customer>>> getTopCustomersBySpending({int limit = 10}) async {
    try {
      final customers = await _customerDao.getTopCustomersBySpending(limit: limit);
      return Success(customers);
    } catch (e, stackTrace) {
      return Failure(AppException.databaseError('Failed to get top customers', e, stackTrace));
    }
  }

  @override
  Future<Result<void>> syncFromRemote() async {
    try {
      final lastSync = await _database.settingsDao.getSetting('customers_last_sync');
      final lastSyncTime = lastSync != null ? DateTime.parse(lastSync.value) : null;

      final response = await _supabaseService.client
          .from('customers')
          .select()
          .gte('updated_at', lastSyncTime?.toIso8601String() ?? '1970-01-01')
          .order('updated_at');

      for (final json in response) {
        final customer = Customer.fromSupabaseJson(json);
        final localCustomer = await _customerDao.getCustomerById(customer.id);

        if (localCustomer == null) {
          await _customerDao.insertCustomer(customer);
        } else if (customer.updatedAt.isAfter(localCustomer.updatedAt)) {
          await _customerDao.updateCustomer(customer);
        }
      }

      await _database.settingsDao.setSetting(
        Setting(key: 'customers_last_sync', value: DateTime.now().toIso8601String()),
      );

      return const Success(null);
    } catch (e, stackTrace) {
      return Failure(AppException.syncError('Failed to sync customers from remote', e, stackTrace));
    }
  }

  String _generateId() => DateTime.now().millisecondsSinceEpoch.toString();
}