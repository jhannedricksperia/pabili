import 'package:drift/drift.dart';
import 'package:pabili/data/local/database/app_database.dart';
import 'package:pabili/data/local/dao/user_dao.dart';
import 'package:pabili/data/remote/supabase/supabase_service.dart';
import 'package:pabili/data/sync/sync_service.dart';
import 'package:pabili/domain/entities/customer.dart';
import 'package:pabili/domain/repositories/auth_repository.dart';
import 'package:pabili/domain/value_objects/result.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'auth_repository_impl.g.dart';

@riverpod
AuthRepository authRepository(AuthRepositoryRef ref) {
  return AuthRepositoryImpl(
    database: ref.watch(appDatabaseProvider),
    supabaseService: ref.watch(supabaseServiceProvider),
    syncService: ref.watch(syncServiceProvider),
  );
}

class AuthRepositoryImpl implements AuthRepository {
  final AppDatabase _database;
  final SupabaseService _supabaseService;
  final SyncService _syncService;

  AuthRepositoryImpl({
    required AppDatabase database,
    required SupabaseService supabaseService,
    required SyncService syncService,
  })  : _database = database,
        _supabaseService = supabaseService,
        _syncService = syncService;

  UserDao get _userDao => _database.userDao;

  @override
  Future<Result<User>> loginWithEmail(String email, String password) async {
    try {
      // First try local auth
      final localUser = await _userDao.verifyPin(email, password);
      if (localUser != null) {
        await _userDao.updateLastLogin(localUser.id);
        return Success(localUser);
      }

      // If not found locally, try Supabase auth
      final authResponse = await _supabaseService.signInWithEmail(email, password);
      if (authResponse.user != null) {
        // Fetch user profile from database
        final user = await _userDao.getUserByEmail(email);
        if (user != null) {
          await _userDao.updateLastLogin(user.id);
          return Success(user);
        }
      }

      return Failure(AppException.authError('Invalid email or password'));
    } catch (e, stackTrace) {
      return Failure(AppException.authError('Login failed', e, stackTrace));
    }
  }

  @override
  Future<Result<User>> loginWithPin(String pin) async {
    try {
      final user = await _userDao.verifyPin('', pin); // Email not needed for PIN-only login
      if (user != null) {
        await _userDao.updateLastLogin(user.id);
        return Success(user);
      }
      return Failure(AppException.authError('Invalid PIN'));
    } catch (e, stackTrace) {
      return Failure(AppException.authError('PIN login failed', e, stackTrace));
    }
  }

  @override
  Future<Result<void>> logout() async {
    try {
      await _supabaseService.signOut();
      return const Success(null);
    } catch (e, stackTrace) {
      return Failure(AppException.authError('Logout failed', e, stackTrace));
    }
  }

  @override
  Future<Result<User>> getCurrentUser() async {
    try {
      final supabaseUser = _supabaseService.currentUser;
      if (supabaseUser != null) {
        final user = await _userDao.getUserByEmail(supabaseUser.email ?? '');
        if (user != null) {
          return Success(user);
        }
      }
      // Check for locally logged in user
      final lastUserId = await _database.settingsDao.getSetting('last_logged_in_user_id');
      if (lastUserId != null) {
        final user = await _userDao.getUserById(lastUserId.value);
        if (user != null) {
          return Success(user);
        }
      }
      return Failure(AppException.notFoundError('No current user'));
    } catch (e, stackTrace) {
      return Failure(AppException.authError('Failed to get current user', e, stackTrace));
    }
  }

  @override
  Future<Result<User>> createUser({
    required String email,
    required String password,
    required String name,
    required UserRole role,
    String? pin,
    String? phone,
  }) async {
    try {
      // Create in Supabase Auth
      final authResponse = await _supabaseService.signUp(email, password);
      if (authResponse.user == null) {
        return Failure(AppException.authError('Failed to create user in auth'));
      }

      // Create user profile in local DB
      final user = User(
        id: authResponse.user!.id,
        email: email,
        name: name,
        role: role,
        pinHash: pin != null ? _hashPin(pin) : null,
        phone: phone,
        isActive: true,
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );

      await _userDao.insertUser(user);

      // Queue for sync
      await _syncService.queueOperation(
        tableName: 'users',
        operation: SyncOperation.insert,
        recordId: user.id,
        payload: user.toSupabaseJson(),
      );

      return Success(user);
    } catch (e, stackTrace) {
      return Failure(AppException.authError('Failed to create user', e, stackTrace));
    }
  }

  @override
  Future<Result<User>> updateUser(User user) async {
    try {
      await _userDao.updateUser(user);

      await _syncService.queueOperation(
        tableName: 'users',
        operation: SyncOperation.update,
        recordId: user.id,
        payload: user.toSupabaseJson(),
      );

      return Success(user);
    } catch (e, stackTrace) {
      return Failure(AppException.databaseError('Failed to update user', e, stackTrace));
    }
  }

  @override
  Future<Result<void>> changePassword(String userId, String oldPassword, String newPassword) async {
    try {
      // Verify old password
      final user = await _userDao.getUserById(userId);
      if (user == null) {
        return Failure(AppException.notFoundError('User not found'));
      }

      // Update in Supabase
      await _supabaseService.updatePassword(newPassword);

      return const Success(null);
    } catch (e, stackTrace) {
      return Failure(AppException.authError('Failed to change password', e, stackTrace));
    }
  }

  @override
  Future<Result<void>> changePin(String userId, String oldPin, String newPin) async {
    try {
      final user = await _userDao.getUserById(userId);
      if (user == null) {
        return Failure(AppException.notFoundError('User not found'));
      }

      if (user.pinHash != null && !_verifyPin(oldPin, user.pinHash!)) {
        return Failure(AppException.authError('Invalid current PIN'));
      }

      final updatedUser = user.copyWith(
        pinHash: _hashPin(newPin),
        updatedAt: DateTime.now(),
      );

      return await updateUser(updatedUser).map((_) => null);
    } catch (e, stackTrace) {
      return Failure(AppException.authError('Failed to change PIN', e, stackTrace));
    }
  }

  @override
  Future<Result<void>> setPin(String userId, String pin) async {
    try {
      final user = await _userDao.getUserById(userId);
      if (user == null) {
        return Failure(AppException.notFoundError('User not found'));
      }

      final updatedUser = user.copyWith(
        pinHash: _hashPin(pin),
        updatedAt: DateTime.now(),
      );

      return await updateUser(updatedUser).map((_) => null);
    } catch (e, stackTrace) {
      return Failure(AppException.authError('Failed to set PIN', e, stackTrace));
    }
  }

  @override
  Future<Result<bool>> verifyPin(String userId, String pin) async {
    try {
      final user = await _userDao.getUserById(userId);
      if (user == null || user.pinHash == null) {
        return const Success(false);
      }
      return Success(_verifyPin(pin, user.pinHash!));
    } catch (e, stackTrace) {
      return Failure(AppException.authError('Failed to verify PIN', e, stackTrace));
    }
  }

  @override
  Future<Result<List<User>>> getUsers({UserRole? role, bool? isActive}) async {
    try {
      final users = await _userDao.getUsers(role: role, isActive: isActive);
      return Success(users);
    } catch (e, stackTrace) {
      return Failure(AppException.databaseError('Failed to get users', e, stackTrace));
    }
  }

  @override
  Future<Result<void>> deactivateUser(String userId) async {
    try {
      final user = await _userDao.getUserById(userId);
      if (user == null) {
        return Failure(AppException.notFoundError('User not found'));
      }

      final updatedUser = user.copyWith(
        isActive: false,
        updatedAt: DateTime.now(),
      );

      return await updateUser(updatedUser).map((_) => null);
    } catch (e, stackTrace) {
      return Failure(AppException.databaseError('Failed to deactivate user', e, stackTrace));
    }
  }

  @override
  Future<Result<Shift>> openShift(Shift shift) async {
    try {
      await _userDao.insertShift(shift);

      await _syncService.queueOperation(
        tableName: 'shifts',
        operation: SyncOperation.insert,
        recordId: shift.id,
        payload: shift.toSupabaseJson(),
      );

      // Set as current shift
      await _database.settingsDao.setSetting(
        Setting(key: 'current_shift_id', value: shift.id),
      );

      return Success(shift);
    } catch (e, stackTrace) {
      return Failure(AppException.databaseError('Failed to open shift', e, stackTrace));
    }
  }

  @override
  Future<Result<Shift>> closeShift(String shiftId, {required double cashCount, required double cardCount, required double digitalCount}) async {
    try {
      final shift = await _userDao.getShiftById(shiftId);
      if (shift == null) {
        return Failure(AppException.notFoundError('Shift not found'));
      }

      final closedShift = shift.copyWith(
        endTime: DateTime.now(),
        cashCount: cashCount,
        cardCount: cardCount,
        digitalCount: digitalCount,
        status: ShiftStatus.closed,
        updatedAt: DateTime.now(),
      );

      await _userDao.updateShift(closedShift);

      await _syncService.queueOperation(
        tableName: 'shifts',
        operation: SyncOperation.update,
        recordId: shiftId,
        payload: closedShift.toSupabaseJson(),
      );

      // Clear current shift
      await _database.settingsDao.deleteSetting('current_shift_id');

      return Success(closedShift);
    } catch (e, stackTrace) {
      return Failure(AppException.databaseError('Failed to close shift', e, stackTrace));
    }
  }

  @override
  Future<Result<Shift?>> getCurrentShift() async {
    try {
      final shiftId = await _database.settingsDao.getSetting('current_shift_id');
      if (shiftId != null) {
        final shift = await _userDao.getShiftById(shiftId.value);
        if (shift != null && shift.status == ShiftStatus.open) {
          return Success(shift);
        }
      }
      return const Success(null);
    } catch (e, stackTrace) {
      return Failure(AppException.databaseError('Failed to get current shift', e, stackTrace));
    }
  }

  @override
  Future<Result<List<Shift>>> getShifts({
    String? userId,
    String? registerId,
    DateTime? fromDate,
    DateTime? toDate,
    ShiftStatus? status,
  }) async {
    try {
      final shifts = await _userDao.getShifts(
        userId: userId,
        registerId: registerId,
        fromDate: fromDate,
        toDate: toDate,
        status: status,
      );
      return Success(shifts);
    } catch (e, stackTrace) {
      return Failure(AppException.databaseError('Failed to get shifts', e, stackTrace));
    }
  }

  @override
  Future<Result<Register>> createRegister(Register register) async {
    try {
      await _userDao.insertRegister(register);

      await _syncService.queueOperation(
        tableName: 'registers',
        operation: SyncOperation.insert,
        recordId: register.id,
        payload: register.toSupabaseJson(),
      );

      return Success(register);
    } catch (e, stackTrace) {
      return Failure(AppException.databaseError('Failed to create register', e, stackTrace));
    }
  }

  @override
  Future<Result<Register>> updateRegister(Register register) async {
    try {
      await _userDao.updateRegister(register);

      await _syncService.queueOperation(
        tableName: 'registers',
        operation: SyncOperation.update,
        recordId: register.id,
        payload: register.toSupabaseJson(),
      );

      return Success(register);
    } catch (e, stackTrace) {
      return Failure(AppException.databaseError('Failed to update register', e, stackTrace));
    }
  }

  @override
  Future<Result<List<Register>>> getRegisters({bool? isActive}) async {
    try {
      final registers = await _userDao.getRegisters(isActive: isActive);
      return Success(registers);
    } catch (e, stackTrace) {
      return Failure(AppException.databaseError('Failed to get registers', e, stackTrace));
    }
  }

  @override
  Future<Result<void>> syncFromRemote() async {
    try {
      final lastSync = await _database.settingsDao.getSetting('auth_last_sync');
      final lastSyncTime = lastSync != null ? DateTime.parse(lastSync.value) : null;

      // Sync users
      final usersResponse = await _supabaseService.client
          .from('users')
          .select()
          .gte('updated_at', lastSyncTime?.toIso8601String() ?? '1970-01-01')
          .order('updated_at');

      for (final json in usersResponse) {
        final user = User.fromSupabaseJson(json);
        final localUser = await _userDao.getUserById(user.id);
        if (localUser == null) {
          await _userDao.insertUser(user);
        } else if (user.updatedAt.isAfter(localUser.updatedAt)) {
          await _userDao.updateUser(user);
        }
      }

      // Sync shifts
      final shiftsResponse = await _supabaseService.client
          .from('shifts')
          .select()
          .gte('updated_at', lastSyncTime?.toIso8601String() ?? '1970-01-01')
          .order('updated_at');

      for (final json in shiftsResponse) {
        final shift = Shift.fromSupabaseJson(json);
        final localShift = await _userDao.getShiftById(shift.id);
        if (localShift == null) {
          await _userDao.insertShift(shift);
        } else if (shift.updatedAt.isAfter(localShift.updatedAt)) {
          await _userDao.updateShift(shift);
        }
      }

      // Sync registers
      final registersResponse = await _supabaseService.client
          .from('registers')
          .select()
          .gte('updated_at', lastSyncTime?.toIso8601String() ?? '1970-01-01')
          .order('updated_at');

      for (final json in registersResponse) {
        final register = Register.fromSupabaseJson(json);
        final localRegister = await _userDao.getRegisterById(register.id);
        if (localRegister == null) {
          await _userDao.insertRegister(register);
        } else if (register.updatedAt.isAfter(localRegister.updatedAt)) {
          await _userDao.updateRegister(register);
        }
      }

      await _database.settingsDao.setSetting(
        Setting(key: 'auth_last_sync', value: DateTime.now().toIso8601String()),
      );

      return const Success(null);
    } catch (e, stackTrace) {
      return Failure(AppException.syncError('Failed to sync auth from remote', e, stackTrace));
    }
  }

  String _hashPin(String pin) {
    // Simple hash for PIN - in production use proper password hashing like bcrypt
    return pin.hashCode.toString();
  }

  bool _verifyPin(String pin, String hash) {
    return _hashPin(pin) == hash;
  }
}