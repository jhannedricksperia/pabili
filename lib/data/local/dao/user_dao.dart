import 'package:drift/drift.dart';
import 'package:crypto/crypto.dart';
import 'dart:convert';
import '../database/app_database.dart';

part 'user_dao.g.dart';

@DriftAccessor(tables: [Users, Roles, Shifts, Registers])
class UserDao extends DatabaseAccessor<AppDatabase> with _$UserDaoMixin {
  UserDao(super.db);

  // ===========================================================================
  // USERS
  // ===========================================================================

  Future<List<User>> getAllUsers({bool activeOnly = true}) {
    final query = select(users);
    if (activeOnly) {
      query.where((u) => u.isActive.equals(true));
    }
    query.orderBy([(u) => OrderingTerm.asc(u.name)]);
    return query.get();
  }

  Future<User?> getUserById(int id) {
    return (select(users)..where((u) => u.id.equals(id))).getSingleOrNull();
  }

  Future<User?> getUserByUuid(String uuid) {
    return (select(users)..where((u) => u.uuid.equals(uuid))).getSingleOrNull();
  }

  Future<User?> getUserByEmail(String email) {
    return (select(users)..where((u) => u.email.equals(email))).getSingleOrNull();
  }

  Future<User?> getUserByPhone(String phone) {
    return (select(users)..where((u) => u.phone.equals(phone))).getSingleOrNull();
  }

  Future<User?> getUserByPin(String pin) {
    final hash = _hashPin(pin);
    return (select(users)..where((u) => u.pinHash.equals(hash) & u.isActive.equals(true))).getSingleOrNull();
  }

  Future<int> insertUser(UsersCompanion user) {
    return into(users).insert(user);
  }

  Future<bool> updateUser(UsersCompanion user) {
    return update(users).replace(user);
  }

  Future<bool> updateLastLogin(int userId) {
    return (update(users)..where((u) => u.id.equals(userId))).write(UsersCompanion(
      lastLoginAt: Value(DateTime.now()),
      syncStatus: const Value('synced'),
      version: users.version.plus(1),
    ));
  }

  Future<int> deleteUser(int id) {
    return (delete(users)..where((u) => u.id.equals(id))).go();
  }

  Future<bool> verifyPin(int userId, String pin) {
    final user = await getUserById(userId);
    if (user == null || user.pinHash == null) return false;
    return user.pinHash == _hashPin(pin);
  }

  Future<bool> setPin(int userId, String pin) {
    return (update(users)..where((u) => u.id.equals(userId))).write(UsersCompanion(
      pinHash: Value(_hashPin(pin)),
      updatedAt: Value(DateTime.now()),
      syncStatus: const Value('pending'),
      version: users.version.plus(1),
    ));
  }

  String _hashPin(String pin) {
    final bytes = utf8.encode('pabili_$pin');
    final digest = sha256.convert(bytes);
    return digest.toString();
  }

  // Bulk for sync
  Future<void> upsertUsers(List<UsersCompanion> usersList) {
    return batch((batch) {
      batch.insertAllOnConflictUpdate(users, usersList);
    });
  }

  // ===========================================================================
  // ROLES
  // ===========================================================================

  Future<List<Role>> getAllRoles() {
    return select(roles).get();
  }

  Future<Role?> getRoleByName(String name) {
    return (select(roles)..where((r) => r.name.equals(name))).getSingleOrNull();
  }

  Future<Role?> getRoleById(int id) {
    return (select(roles)..where((r) => r.id.equals(id))).getSingleOrNull();
  }

  Future<Map<String, dynamic>?> getPermissionsForRole(String roleName) {
    return (select(roles)..where((r) => r.name.equals(roleName)))
        .map((r) => r.permissions)
        .getSingleOrNull();
  }

  // ===========================================================================
  // SHIFTS
  // ===========================================================================

  Future<Shift?> getCurrentShift(int registerId) {
    return (select(shifts)
      ..where((s) => s.registerId.equals(registerId) & s.status.equals('open'))
      ..orderBy([(s) => OrderingTerm.desc(s.openedAt)])
      ..limit(1))
      .getSingleOrNull();
  }

  Future<Shift?> getShiftById(int id) {
    return (select(shifts)..where((s) => s.id.equals(id))).getSingleOrNull();
  }

  Future<Shift?> getShiftByUuid(String uuid) {
    return (select(shifts)..where((s) => s.uuid.equals(uuid))).getSingleOrNull();
  }

  Future<List<Shift>> getShiftsForRegister(int registerId, {DateTime? start, DateTime? end}) {
    final query = select(shifts)..where((s) => s.registerId.equals(registerId));
    if (start != null) {
      query.where((s) => s.openedAt.isBiggerOrEqualValue(start));
    }
    if (end != null) {
      query.where((s) => s.openedAt.isSmallerOrEqualValue(end));
    }
    query.orderBy([(s) => OrderingTerm.desc(s.openedAt)]);
    return query.get();
  }

  Future<List<Shift>> getShiftsForUser(int userId, {DateTime? start, DateTime? end}) {
    final query = select(shifts)..where((s) => s.userId.equals(userId));
    if (start != null) {
      query.where((s) => s.openedAt.isBiggerOrEqualValue(start));
    }
    if (end != null) {
      query.where((s) => s.openedAt.isSmallerOrEqualValue(end));
    }
    query.orderBy([(s) => OrderingTerm.desc(s.openedAt)]);
    return query.get();
  }

  Future<int> openShift(ShiftsCompanion shift) {
    return into(shifts).insert(shift);
  }

  Future<bool> closeShift(int shiftId, double closingCash, double expectedCash) {
    return (update(shifts)..where((s) => s.id.equals(shiftId))).write(ShiftsCompanion(
      closingCash: Value(closingCash),
      expectedCash: Value(expectedCash),
      status: const Value('closed'),
      closedAt: Value(DateTime.now()),
      syncStatus: const Value('pending'),
      version: shifts.version.plus(1),
    ));
  }

  Future<int> getOpenShiftCount(int registerId) {
    return (select(shifts)
      ..where((s) => s.registerId.equals(registerId) & s.status.equals('open')))
      .get()
      .then((list) => list.length);
  }

  // ===========================================================================
  // REGISTERS
  // ===========================================================================

  Future<List<Register>> getAllRegisters({bool activeOnly = true}) {
    final query = select(registers);
    if (activeOnly) {
      query.where((r) => r.isActive.equals(true));
    }
    query.orderBy([(r) => OrderingTerm.asc(r.name)]);
    return query.get();
  }

  Future<Register?> getRegisterById(int id) {
    return (select(registers)..where((r) => r.id.equals(id))).getSingleOrNull();
  }

  Future<Register?> getRegisterByUuid(String uuid) {
    return (select(registers)..where((r) => r.uuid.equals(uuid))).getSingleOrNull();
  }

  Future<int> insertRegister(RegistersCompanion register) {
    return into(registers).insert(register);
  }

  Future<bool> updateRegister(RegistersCompanion register) {
    return update(registers).replace(register);
  }
}