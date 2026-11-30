import 'package:pabili/domain/entities/customer.dart';
import 'package:pabili/domain/value_objects/pagination.dart';
import 'package:pabili/domain/value_objects/result.dart';

abstract class CustomerRepository {
  Future<Result<List<Customer>>> getCustomers({
    String? search,
    CustomerTier? tier,
    bool? hasCredit,
    int? limit,
    int? offset,
  });

  Future<Result<Customer?>> getCustomerById(String id);

  Future<Result<Customer?>> getCustomerByPhone(String phone);

  Future<Result<Customer?>> getCustomerByEmail(String email);

  Future<Result<Customer>> createCustomer(Customer customer);

  Future<Result<Customer>> updateCustomer(Customer customer);

  Future<Result<void>> deleteCustomer(String id);

  Future<Result<void>> addLoyaltyPoints(String customerId, int points, {String? description});

  Future<Result<void>> redeemLoyaltyPoints(String customerId, int points, {String? description});

  Future<Result<void>> addStoreCredit(String customerId, double amount, {String? description});

  Future<Result<void>> useStoreCredit(String customerId, double amount, {String? description});

  Future<Result<List<CustomerTransaction>>> getCustomerTransactions(
    String customerId, {
    int? limit,
    int? offset,
  });

  Future<Result<List<Customer>>> getCustomersWithLowCredit({double threshold = 0});

  Future<Result<List<Customer>>> getTopCustomersBySpending({int limit = 10});

  Future<Result<void>> syncFromRemote();
}