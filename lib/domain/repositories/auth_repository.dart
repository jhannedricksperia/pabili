import 'package:pabili/domain/entities/customer.dart';
import 'package:pabili/domain/value_objects/result.dart';

abstract class AuthRepository {
  Future<Result<User>> loginWithEmail(String email, String password);

  Future<Result<User>> loginWithPin(String pin);

  Future<Result<void>> logout();

  Future<Result<User>> getCurrentUser();

  Future<Result<User>> createUser({
    required String email,
    required String password,
    required String name,
    required UserRole role,
    String? pin,
    String? phone,
  });

  Future<Result<User>> updateUser(User user);

  Future<Result<void>> changePassword(String userId, String oldPassword, String newPassword);

  Future<Result<void>> changePin(String userId, String oldPin, String newPin);

  Future<Result<void>> setPin(String userId, String pin);

  Future<Result<bool>> verifyPin(String userId, String pin);

  Future<Result<List<User>>> getUsers({UserRole? role, bool? isActive});

  Future<Result<void>> deactivateUser(String userId);

  Future<Result<Shift>> openShift(Shift shift);

  Future<Result<Shift>> closeShift(String shiftId, {
    required double cashCount,
    required double cardCount,
    required double digitalCount,
  });

  Future<Result<Shift?>> getCurrentShift();

  Future<Result<List<Shift>>> getShifts({
    String? userId,
    String? registerId,
    DateTime? fromDate,
    DateTime? toDate,
    ShiftStatus? status,
  });

  Future<Result<Register>> createRegister(Register register);

  Future<Result<Register>> updateRegister(Register register);

  Future<Result<List<Register>>> getRegisters({bool? isActive});

  Future<Result<void>> syncFromRemote();

  Stream<User?> get authStateChanges;
}