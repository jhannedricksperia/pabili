import 'dart:io';
import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as p;
import 'package:sqlite3_flutter_libs/sqlite3_flutter_libs.dart';
import 'package:sqlite3/sqlite3.dart';
import 'package:synchronized/synchronized.dart';

part 'app_database.g.dart';

// =============================================================================
// TABLES
// =============================================================================

/// Users/Staff
@DataClassName('User')
class Users extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get uuid => text().unique()();
  TextColumn get email => text().nullable()();
  TextColumn get phone => text().nullable()();
  TextColumn get name => text()();
  TextColumn get role => text().withDefault(const Constant('cashier'))();
  TextColumn get pinHash => text().nullable()();
  TextColumn get avatarUrl => text().nullable()();
  BoolColumn get isActive => boolean().withDefault(const Constant(true))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get lastLoginAt => dateTime().nullable()();
  TextColumn get syncStatus => text().withDefault(const Constant('synced'))();
  IntColumn get version => integer().withDefault(const Constant(1))();
}

/// Roles & Permissions
@DataClassName('Role')
class Roles extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text().unique()();
  TextColumn get description => text().nullable()();
  TextColumn get permissions => text().map(const _PermissionsMap())(); // JSON
  BoolColumn get isSystem => boolean().withDefault(const Constant(false))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
}

/// Categories
@DataClassName('Category')
class Categories extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get uuid => text().unique()();
  TextColumn get name => text()();
  TextColumn get description => text().nullable()();
  TextColumn get imageUrl => text().nullable()();
  IntColumn get sortOrder => integer().withDefault(const Constant(0))();
  BoolColumn get isActive => boolean().withDefault(const Constant(true))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();
  TextColumn get syncStatus => text().withDefault(const Constant('synced'))();
  IntColumn get version => integer().withDefault(const Constant(1))();
}

/// Products
@DataClassName('Product')
class Products extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get uuid => text().unique()();
  TextColumn get sku => text().unique()();
  TextColumn get barcode => text().nullable()();
  TextColumn get name => text()();
  TextColumn get description => text().nullable()();
  IntColumn get categoryId => integer().nullable().references(Categories, #id, onDelete: KeyAction.setNull)();
  RealColumn get price => real()();
  RealColumn get costPrice => real().nullable()();
  RealColumn get taxRate => real().withDefault(const Constant(0.12))();
  TextColumn get unit => text().withDefault(const Constant('pcs'))();
  BoolColumn get trackStock => boolean().withDefault(const Constant(true))();
  IntColumn get minStock => integer().withDefault(const Constant(5))();
  TextColumn get imageUrl => text().nullable()();
  BoolColumn get isActive => boolean().withDefault(const Constant(true))();
  BoolColumn get isFeatured => boolean().withDefault(const Constant(false))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();
  TextColumn get syncStatus => text().withDefault(const Constant('synced'))();
  IntColumn get version => integer().withDefault(const Constant(1))();
}

/// Product Variants
@DataClassName('ProductVariant')
class ProductVariants extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get uuid => text().unique()();
  IntColumn get productId => integer().references(Products, #id, onDelete: KeyAction.cascade)();
  TextColumn get name => text()();
  TextColumn get sku => text().unique()();
  TextColumn get barcode => text().nullable()();
  RealColumn get price => real()();
  RealColumn get costPrice => real().nullable()();
  IntColumn get stock => integer().withDefault(const Constant(0))();
  IntColumn get minStock => integer().withDefault(const Constant(0))();
  BoolColumn get isActive => boolean().withDefault(const Constant(true))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();
  TextColumn get syncStatus => text().withDefault(const Constant('synced'))();
  IntColumn get version => integer().withDefault(const Constant(1))();
}

/// Stock Levels (denormalized for fast queries)
@DataClassName('StockLevel')
class StockLevels extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get productId => integer().references(Products, #id, onDelete: KeyAction.cascade)();
  IntColumn get variantId => integer().nullable().references(ProductVariants, #id, onDelete: KeyAction.cascade)();
  IntColumn get quantity => integer().withDefault(const Constant(0))();
  IntColumn get reserved => integer().withDefault(const Constant(0))();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column> get primaryKey => {productId, variantId};
}

/// Stock Movements
@DataClassName('StockMovement')
class StockMovements extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get uuid => text().unique()();
  IntColumn get productId => integer().references(Products, #id, onDelete: KeyAction.cascade)();
  IntColumn get variantId => integer().nullable().references(ProductVariants, #id, onDelete: KeyAction.setNull)();
  TextColumn get type => text()(); // in, out, adjustment, transfer, return
  IntColumn get quantity => integer()();
  IntColumn get previousQuantity => integer()();
  IntColumn get newQuantity => integer()();
  TextColumn get reason => text().nullable()();
  TextColumn get referenceId => text().nullable(); // order_id, transfer_id, etc.
  IntColumn get userId => integer().nullable().references(Users, #id, onDelete: KeyAction.setNull)();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  TextColumn get syncStatus => text().withDefault(const Constant('pending'))();
  IntColumn get version => integer().withDefault(const Constant(1))();
}

/// Orders
@DataClassName('Order')
class Orders extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get uuid => text().unique()();
  TextColumn get orderNumber => text().unique()();
  IntColumn get userId => integer().references(Users, #id, onDelete: KeyAction.setNull)();
  IntColumn get customerId => integer().nullable().references(Customers, #id, onDelete: KeyAction.setNull)();
  TextColumn get status => text().withDefault(const Constant('pending'))(); // pending, completed, cancelled, refunded, on_hold
  RealColumn get subtotal => real()();
  RealColumn get discountTotal => real().withDefault(const Constant(0))();
  RealColumn get taxTotal => real().withDefault(const Constant(0))();
  RealColumn get total => real()();
  RealColumn get paidAmount => real().withDefault(const Constant(0))();
  RealColumn get changeAmount => real().withDefault(const Constant(0))();
  TextColumn get paymentMethods => text().map(const _PaymentMethodsMap())(); // JSON
  TextColumn get notes => text().nullable()();
  DateTimeColumn get completedAt => dateTime().nullable()();
  DateTimeColumn get syncedAt => dateTime().nullable()();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();
  TextColumn get syncStatus => text().withDefault(const Constant('pending'))();
  IntColumn get version => integer().withDefault(const Constant(1))();
}

/// Order Items
@DataClassName('OrderItem')
class OrderItems extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get uuid => text().unique()();
  IntColumn get orderId => integer().references(Orders, #id, onDelete: KeyAction.cascade)();
  IntColumn get productId => integer().references(Products, #id, onDelete: KeyAction.restrict)();
  IntColumn get variantId => integer().nullable().references(ProductVariants, #id, onDelete: KeyAction.setNull)();
  IntColumn get quantity => integer()();
  RealColumn get unitPrice => real()();
  RealColumn get discount => real().withDefault(const Constant(0))();
  RealColumn get taxRate => real().withDefault(const Constant(0.12))();
  RealColumn get total => real()();
  TextColumn get notes => text().nullable()();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  TextColumn get syncStatus => text().withDefault(const Constant('pending'))();
  IntColumn get version => integer().withDefault(const Constant(1))();
}

/// Payments
@DataClassName('Payment')
class Payments extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get uuid => text().unique()();
  IntColumn get orderId => integer().references(Orders, #id, onDelete: KeyAction.cascade)();
  TextColumn get method => text()(); // cash, card, gcash, maya, credit, split
  RealColumn get amount => real()();
  TextColumn get reference => text().nullable()();
  TextColumn get status => text().withDefault(const Constant('completed'))(); // pending, completed, failed, refunded
  TextColumn get terminalData => text().map(const _TerminalDataMap())(); // JSON
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  TextColumn get syncStatus => text().withDefault(const Constant('pending'))();
  IntColumn get version => integer().withDefault(const Constant(1))();
}

/// Customers
@DataClassName('Customer')
class Customers extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get uuid => text().unique()();
  TextColumn get code => text().unique()();
  TextColumn get name => text()();
  TextColumn get phone => text().nullable()();
  TextColumn get email => text().nullable()();
  TextColumn get address => text().nullable()();
  IntColumn get loyaltyPoints => integer().withDefault(const Constant(0))();
  RealColumn get creditLimit => real().withDefault(const Constant(0))();
  RealColumn get balance => real().withDefault(const Constant(0))();
  TextColumn get tier => text().withDefault(const Constant('regular'))(); // regular, silver, gold, vip
  TextColumn get metadata => text().map(const _MetadataMap())(); // JSON
  BoolColumn get isActive => boolean().withDefault(const Constant(true))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();
  TextColumn get syncStatus => text().withDefault(const Constant('synced'))();
  IntColumn get version => integer().withDefault(const Constant(1))();
}

/// Customer Transactions (loyalty, credit)
@DataClassName('CustomerTransaction')
class CustomerTransactions extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get uuid => text().unique()();
  IntColumn get customerId => integer().references(Customers, #id, onDelete: KeyAction.cascade)();
  TextColumn get type => text()(); // loyalty_earned, loyalty_redeemed, credit_charge, credit_payment, adjustment
  RealColumn get amount => real()();
  RealColumn get balanceAfter => real()();
  TextColumn get referenceId => text().nullable()();
  TextColumn get notes => text().nullable()();
  IntColumn get userId => integer().nullable().references(Users, #id, onDelete: KeyAction.setNull)();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  TextColumn get syncStatus => text().withDefault(const Constant('pending'))();
  IntColumn get version => integer().withDefault(const Constant(1))();
}

/// Settings
@DataClassName('Setting')
class Settings extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get key => text().unique()();
  TextColumn get value => text().map(const _SettingValueMap())(); // JSON
  TextColumn get description => text().nullable()();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();
}

/// Registers
@DataClassName('Register')
class Registers extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get uuid => text().unique()();
  TextColumn get name => text()();
  IntColumn get locationId => integer().nullable()();
  TextColumn get printerId => text().nullable()();
  TextColumn get displayId => text().nullable()();
  BoolColumn get isActive => boolean().withDefault(const Constant(true))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
}

/// Shifts
@DataClassName('Shift')
class Shifts extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get uuid => text().unique()();
  IntColumn get registerId => integer().references(Registers, #id, onDelete: KeyAction.restrict)();
  IntColumn get userId => integer().references(Users, #id, onDelete: KeyAction.restrict)();
  RealColumn get openingCash => real().withDefault(const Constant(0))();
  RealColumn get closingCash => real().nullable()();
  RealColumn get expectedCash => real().nullable()();
  TextColumn get status => text().withDefault(const Constant('open'))(); // open, closed, reconciling
  DateTimeColumn get openedAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get closedAt => dateTime().nullable()();
  TextColumn get syncStatus => text().withDefault(const Constant('pending'))();
  IntColumn get version => integer().withDefault(const Constant(1))();
}

/// Sync Queue
@DataClassName('SyncQueue')
class SyncQueue extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get tableName => text()();
  TextColumn get recordUuid => text()();
  TextColumn get operation => text()(); // insert, update, delete
  TextColumn get data => text().map(const _SyncDataMap())(); // JSON
  IntColumn get retryCount => integer().withDefault(const Constant(0))();
  TextColumn get lastError => text().nullable()();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get nextRetryAt => dateTime().nullable()();
}

// =============================================================================
// TYPE CONVERTERS
// =============================================================================

class _PermissionsMap extends TypeConverter<Map<String, dynamic>, String> {
  const _PermissionsMap();
  @override
  Map<String, dynamic> fromSql(String fromDb) {
    return const JsonCodec().decode(fromDb);
  }
  @override
  String toSql(Map<String, dynamic> value) {
    return const JsonCodec().encode(value);
  }
}

class _PaymentMethodsMap extends TypeConverter<List<Map<String, dynamic>>, String> {
  const _PaymentMethodsMap();
  @override
  List<Map<String, dynamic>> fromSql(String fromDb) {
    return List<Map<String, dynamic>>.from(const JsonCodec().decode(fromDb));
  }
  @override
  String toSql(List<Map<String, dynamic>> value) {
    return const JsonCodec().encode(value);
  }
}

class _TerminalDataMap extends TypeConverter<Map<String, dynamic>, String> {
  const _TerminalDataMap();
  @override
  Map<String, dynamic> fromSql(String fromDb) {
    return const JsonCodec().decode(fromDb);
  }
  @override
  String toSql(Map<String, dynamic> value) {
    return const JsonCodec().encode(value);
  }
}

class _MetadataMap extends TypeConverter<Map<String, dynamic>, String> {
  const _MetadataMap();
  @override
  Map<String, dynamic> fromSql(String fromDb) {
    return const JsonCodec().decode(fromDb);
  }
  @override
  String toSql(Map<String, dynamic> value) {
    return const JsonCodec().encode(value);
  }
}

class _SettingValueMap extends TypeConverter<dynamic, String> {
  const _SettingValueMap();
  @override
  dynamic fromSql(String fromDb) {
    return const JsonCodec().decode(fromDb);
  }
  @override
  String toSql(dynamic value) {
    return const JsonCodec().encode(value);
  }
}

class _SyncDataMap extends TypeConverter<Map<String, dynamic>, String> {
  const _SyncDataMap();
  @override
  Map<String, dynamic> fromSql(String fromDb) {
    return const JsonCodec().decode(fromDb);
  }
  @override
  String toSql(Map<String, dynamic> value) {
    return const JsonCodec().encode(value);
  }
}

// =============================================================================
// DATABASE CLASS
// =============================================================================

@DriftDatabase(tables: [
  Users,
  Roles,
  Categories,
  Products,
  ProductVariants,
  StockLevels,
  StockMovements,
  Orders,
  OrderItems,
  Payments,
  Customers,
  CustomerTransactions,
  Settings,
  Registers,
  Shifts,
  SyncQueue,
])
class AppDatabase extends _$AppDatabase {
  static final Lock _lock = Lock();

  AppDatabase() : super(_openConnection());

  @override
  int get schemaVersion => 1;

  @override
  MigrationStrategy get migration {
    return MigrationStrategy(
      onCreate: (Migrator m) async {
        await m.createAll();
        await _seedData(m);
      },
      onUpgrade: (Migrator m, int from, int to) async {
        // Handle migrations here
      },
      beforeOpen: (details) async {
        await customStatement('PRAGMA foreign_keys = ON');
        await customStatement('PRAGMA journal_mode = WAL');
        await customStatement('PRAGMA busy_timeout = 5000');
      },
    );
  }

  Future<void> _seedData(Migrator m) async {
    // Insert default roles
    await m.insertAll(roles, [
      RolesCompanion.insert(
        name: 'admin',
        description: 'Full access',
        permissions: const JsonCodec().encode({'all': true}),
        isSystem: true,
      ),
      RolesCompanion.insert(
        name: 'manager',
        description: 'Manage products, inventory, reports',
        permissions: const JsonCodec().encode({
          'products': ['read', 'write'],
          'inventory': ['read', 'write'],
          'reports': ['read'],
          'customers': ['read', 'write'],
          'settings': ['read'],
        }),
        isSystem: true,
      ),
      RolesCompanion.insert(
        name: 'cashier',
        description: 'Process sales, basic inventory',
        permissions: const JsonCodec().encode({
          'products': ['read'],
          'orders': ['read', 'write'],
          'customers': ['read'],
        }),
        isSystem: true,
      ),
      RolesCompanion.insert(
        name: 'staff',
        description: 'Limited access',
        permissions: const JsonCodec().encode({
          'products': ['read'],
          'orders': ['read'],
        }),
        isSystem: true,
      ),
    ]);

    // Insert default settings
    await m.insertAll(settings, [
      SettingsCompanion.insert(
        key: 'receipt_header',
        value: const JsonCodec().encode('PABILI POS\nThank you for shopping!'),
        description: 'Receipt header text',
      ),
      SettingsCompanion.insert(
        key: 'receipt_footer',
        value: const JsonCodec().encode('Visit us again!'),
        description: 'Receipt footer text',
      ),
      SettingsCompanion.insert(
        key: 'auto_print',
        value: const JsonCodec().encode(true),
        description: 'Auto print receipt after sale',
      ),
      SettingsCompanion.insert(
        key: 'sound_enabled',
        value: const JsonCodec().encode(true),
        description: 'Enable sound effects',
      ),
      SettingsCompanion.insert(
        key: 'haptic_enabled',
        value: const JsonCodec().encode(true),
        description: 'Enable haptic feedback',
      ),
      SettingsCompanion.insert(
        key: 'tax_rate',
        value: const JsonCodec().encode(0.12),
        description: 'Default tax rate (12% VAT)',
      ),
      SettingsCompanion.insert(
        key: 'currency',
        value: const JsonCodec().encode('PHP'),
        description: 'Default currency',
      ),
      SettingsCompanion.insert(
        key: 'language',
        value: const JsonCodec().encode('en'),
        description: 'Default language',
      ),
      SettingsCompanion.insert(
        key: 'cash_drawer_enabled',
        value: const JsonCodec().encode(true),
        description: 'Open cash drawer on cash payment',
      ),
    ]);

    // Insert default category
    await m.insert(categories, CategoriesCompanion.insert(
      uuid: const Uuid().v4(),
      name: 'General',
      description: 'General products',
      sortOrder: 0,
    ));
  }

  // Stream for database events
  Stream<void> get beforeOpenStream => Stream.periodic(const Duration(seconds: 30)).asyncMap((_) {
    return customStatement('PRAGMA wal_checkpoint(TRUNCATE)');
  });
}

// =============================================================================
// CONNECTION
// =============================================================================

LazyDatabase _openConnection() {
  return LazyDatabase(() async {
    final dbFolder = await getApplicationDocumentsDirectory();
    final file = File(p.join(dbFolder.path, AppConstants.localDbName));

    // Use sqlite3_flutter_libs for better performance
    if (Platform.isAndroid || Platform.isIOS) {
      await applyWorkaroundToOpenSqlite3OnAndroid();
    }

    return NativeDatabase.createInBackground(
      file,
      setup: (db) {
        db.execute('PRAGMA foreign_keys = ON');
        db.execute('PRAGMA journal_mode = WAL');
        db.execute('PRAGMA busy_timeout = 5000');
        db.execute('PRAGMA synchronous = NORMAL');
        db.execute('PRAGMA cache_size = -32768'); // 32MB cache
        db.execute('PRAGMA temp_store = MEMORY');
        db.execute('PRAGMA mmap_size = 268435456'); // 256MB mmap
      },
    );
  });
}

// =============================================================================
// DAO INTERFACES (will be generated)
// =============================================================================

// These will be implemented in separate DAO files