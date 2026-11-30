import 'package:drift/drift.dart';
import 'package:pabili/data/local/database/app_database.dart';
import 'package:pabili/data/local/prefs/preferences_service.dart';
import 'package:pabili/domain/value_objects/result.dart';

class DatabaseInitializer {
  static Future<Result<void>> initialize(AppDatabase database, PreferencesService prefs) async {
    try {
      // Run migrations
      await database.migrateAll();

      // Seed default data if first run
      final isFirstRun = prefs.getBool('database_seeded') ?? false;
      if (!isFirstRun) {
        await _seedDefaultData(database);
        await prefs.setBool('database_seeded', true);
      }

      return const Success(null);
    } catch (e, stackTrace) {
      return Failure(Exception('Failed to initialize database: $e'));
    }
  }

  static Future<void> _seedDefaultData(AppDatabase database) async {
    // Seed categories
    final categories = [
      CategoriesCompanion.insert(
        uuid: 'cat-1',
        name: 'Food',
        description: 'Food items',
        sortOrder: 1,
        color: '#EF4444',
        icon: 'restaurant',
      ),
      CategoriesCompanion.insert(
        uuid: 'cat-2',
        name: 'Beverages',
        description: 'Drinks and beverages',
        sortOrder: 2,
        color: '#3B82F6',
        icon: 'local_drink',
      ),
      CategoriesCompanion.insert(
        uuid: 'cat-3',
        name: 'Snacks',
        description: 'Snack items',
        sortOrder: 3,
        color: '#F59E0B',
        icon: 'cookie',
      ),
      CategoriesCompanion.insert(
        uuid: 'cat-4',
        name: 'Household',
        description: 'Household essentials',
        sortOrder: 4,
        color: '#8B5CF6',
        icon: 'home',
      ),
      CategoriesCompanion.insert(
        uuid: 'cat-5',
        name: 'Personal Care',
        description: 'Personal care products',
        sortOrder: 5,
        color: '#EC4899',
        icon: 'face',
      ),
    ];

    for (final category in categories) {
      await database.into(database.categories).insert(category);
    }

    // Seed default user roles and permissions
    final users = [
      UsersCompanion.insert(
        uuid: 'admin-user',
        email: 'admin@pabili.com',
        name: 'Administrator',
        role: 'admin',
        isActive: true,
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      ),
      UsersCompanion.insert(
        uuid: 'cashier-user',
        email: 'cashier@pabili.com',
        name: 'Cashier',
        role: 'cashier',
        isActive: true,
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      ),
    ];

    for (final user in users) {
      await database.into(database.users).insert(user);
    }

    // Seed registers
    final registers = [
      RegistersCompanion.insert(
        uuid: 'register-1',
        name: 'Main Register',
        location: 'Front Counter',
        isActive: true,
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      ),
    ];

    for (final register in registers) {
      await database.into(database.registers).insert(register);
    }

    // Seed default settings
    final settings = [
      SettingsCompanion.insert(
        key: 'dark_mode',
        value: 'false',
        description: 'Enable dark mode',
      ),
      SettingsCompanion.insert(
        key: 'sound_enabled',
        value: 'true',
        description: 'Enable sound effects',
      ),
      SettingsCompanion.insert(
        key: 'haptic_enabled',
        value: 'true',
        description: 'Enable haptic feedback',
      ),
      SettingsCompanion.insert(
        key: 'language',
        value: 'en',
        description: 'App language',
      ),
      SettingsCompanion.insert(
        key: 'currency',
        value: 'PHP',
        description: 'Currency code',
      ),
      SettingsCompanion.insert(
        key: 'auto_print_receipt',
        value: 'false',
        description: 'Auto print receipt after sale',
      ),
      SettingsCompanion.insert(
        key: 'show_tax_on_receipt',
        value: 'true',
        description: 'Show tax on receipt',
      ),
      SettingsCompanion.insert(
        key: 'show_discount_on_receipt',
        value: 'true',
        description: 'Show discount on receipt',
      ),
      SettingsCompanion.insert(
        key: 'receipt_width',
        value: '58',
        description: 'Receipt paper width in mm',
      ),
      SettingsCompanion.insert(
        key: 'default_tax_rate',
        value: '0.12',
        description: 'Default tax rate (12%)',
      ),
      SettingsCompanion.insert(
        key: 'business_name',
        value: 'PABILI',
        description: 'Business name',
      ),
      SettingsCompanion.insert(
        key: 'printer_connection_type',
        value: 'bluetooth',
        description: 'Printer connection type',
      ),
      SettingsCompanion.insert(
        key: 'printer_paper_width',
        value: '58',
        description: 'Printer paper width in mm',
      ),
      SettingsCompanion.insert(
        key: 'printer_auto_cut',
        value: 'true',
        description: 'Auto cut paper after print',
      ),
      SettingsCompanion.insert(
        key: 'scanner_type',
        value: 'camera',
        description: 'Scanner type',
      ),
      SettingsCompanion.insert(
        key: 'scanner_beep_enabled',
        value: 'true',
        description: 'Scanner beep sound',
      ),
      SettingsCompanion.insert(
        key: 'scanner_vibration_enabled',
        value: 'true',
        description: 'Scanner vibration feedback',
      ),
      SettingsCompanion.insert(
        key: 'sync_auto',
        value: 'true',
        description: 'Auto sync enabled',
      ),
      SettingsCompanion.insert(
        key: 'sync_interval_minutes',
        value: '15',
        description: 'Sync interval in minutes',
      ),
      SettingsCompanion.insert(
        key: 'sync_wifi_only',
        value: 'false',
        description: 'Sync only on WiFi',
      ),
      SettingsCompanion.insert(
        key: 'sync_charging_only',
        value: 'false',
        description: 'Sync only when charging',
      ),
    ];

    for (final setting in settings) {
      await database.into(database.settings).insert(setting);
    }
  }
}