import 'package:drift/drift.dart';
import '../database/app_database.dart';

part 'settings_dao.g.dart';

@DriftAccessor(tables: [Settings, SyncQueue])
class SettingsDao extends DatabaseAccessor<AppDatabase> with _$SettingsDaoMixin {
  SettingsDao(super.db);

  // ===========================================================================
  // SETTINGS
  // ===========================================================================

  Future<Map<String, dynamic>> getAllSettings() {
    return select(settings).get().then((list) => {
      for (final s in list) s.key: s.value,
    });
  }

  Future<dynamic> getSetting(String key, {dynamic defaultValue}) {
    return (select(settings)..where((s) => s.key.equals(key)))
        .map((s) => s.value)
        .getSingleOrNull()
      ?? defaultValue;
  }

  Future<String?> getStringSetting(String key, {String? defaultValue}) {
    return getSetting(key, defaultValue: defaultValue) as Future<String?>?;
  }

  Future<int?> getIntSetting(String key, {int? defaultValue}) {
    return getSetting(key, defaultValue: defaultValue) as Future<int?>?;
  }

  Future<double?> getDoubleSetting(String key, {double? defaultValue}) {
    return getSetting(key, defaultValue: defaultValue) as Future<double?>?;
  }

  Future<bool?> getBoolSetting(String key, {bool? defaultValue}) {
    return getSetting(key, defaultValue: defaultValue) as Future<bool?>?;
  }

  Future<void> setSetting(String key, dynamic value, {String? description}) {
    return into(settings).insertOnConflictUpdate(SettingsCompanion(
      key: Value(key),
      value: Value(value),
      description: description != null ? Value(description) : const Value.absent(),
      updatedAt: Value(DateTime.now()),
    ));
  }

  Future<void> setSettings(Map<String, dynamic> settingsMap) {
    return batch((batch) {
      for (final entry in settingsMap.entries) {
        batch.insertOnConflictUpdate(settings, SettingsCompanion(
          key: Value(entry.key),
          value: Value(entry.value),
          updatedAt: Value(DateTime.now()),
        ));
      }
    });
  }

  Future<void> deleteSetting(String key) {
    return (delete(settings)..where((s) => s.key.equals(key))).go();
  }

  // Specific setting getters
  Future<ReceiptSettings> getReceiptSettings() async {
    final header = await getStringSetting('receipt_header', defaultValue: 'PABILI POS\nThank you for shopping!');
    final footer = await getStringSetting('receipt_footer', defaultValue: 'Visit us again!');
    final autoPrint = await getBoolSetting('auto_print', defaultValue: true);
    final showTax = await getBoolSetting('show_tax', defaultValue: true);
    final showDiscount = await getBoolSetting('show_discount', defaultValue: true);
    final width = await getIntSetting('receipt_width', defaultValue: 32);

    return ReceiptSettings(
      header: header,
      footer: footer,
      autoPrint: autoPrint,
      showTax: showTax,
      showDiscount: showDiscount,
      width: width,
    );
  }

  Future<void> saveReceiptSettings(ReceiptSettings settings) {
    return setSettings({
      'receipt_header': settings.header,
      'receipt_footer': settings.footer,
      'auto_print': settings.autoPrint,
      'show_tax': settings.showTax,
      'show_discount': settings.showDiscount,
      'receipt_width': settings.width,
    });
  }

  Future<HardwareSettings> getHardwareSettings() async {
    final printerMac = await getStringSetting('printer_mac');
    final printerType = await getStringSetting('printer_type', defaultValue: 'bluetooth');
    final cashDrawerEnabled = await getBoolSetting('cash_drawer_enabled', defaultValue: true);
    final scannerType = await getStringSetting('scanner_type', defaultValue: 'camera');

    return HardwareSettings(
      printerMac: printerMac,
      printerType: printerType,
      cashDrawerEnabled: cashDrawerEnabled,
      scannerType: scannerType,
    );
  }

  Future<void> saveHardwareSettings(HardwareSettings settings) {
    return setSettings({
      'printer_mac': settings.printerMac,
      'printer_type': settings.printerType,
      'cash_drawer_enabled': settings.cashDrawerEnabled,
      'scanner_type': settings.scannerType,
    });
  }

  Future<AppSettings> getAppSettings() async {
    final soundEnabled = await getBoolSetting('sound_enabled', defaultValue: true);
    final hapticEnabled = await getBoolSetting('haptic_enabled', defaultValue: true);
    final language = await getStringSetting('language', defaultValue: 'en');
    final currency = await getStringSetting('currency', defaultValue: 'PHP');
    final taxRate = await getDoubleSetting('tax_rate', defaultValue: 0.12);
    final darkMode = await getBoolSetting('dark_mode', defaultValue: false);

    return AppSettings(
      soundEnabled: soundEnabled,
      hapticEnabled: hapticEnabled,
      language: language,
      currency: currency,
      taxRate: taxRate,
      darkMode: darkMode,
    );
  }

  Future<void> saveAppSettings(AppSettings settings) {
    return setSettings({
      'sound_enabled': settings.soundEnabled,
      'haptic_enabled': settings.hapticEnabled,
      'language': settings.language,
      'currency': settings.currency,
      'tax_rate': settings.taxRate,
      'dark_mode': settings.darkMode,
    });
  }

  // ===========================================================================
  // SYNC QUEUE
  // ===========================================================================

  Future<List<SyncQueueEntry>> getPendingSyncItems({int limit = 100}) {
    return (select(syncQueue)
      ..where((s) => s.nextRetryAt.isNull() | s.nextRetryAt.isSmallerOrEqualValue(DateTime.now()))
      ..orderBy([(s) => OrderingTerm.asc(s.createdAt)])
      ..limit(limit))
      .get();
  }

  Future<int> getPendingSyncCount() {
    return (select(syncQueue)
      ..where((s) => s.nextRetryAt.isNull() | s.nextRetryAt.isSmallerOrEqualValue(DateTime.now())))
      .get()
      .then((list) => list.length);
  }

  Future<int> addToSyncQueue({
    required String tableName,
    required String recordUuid,
    required String operation, // insert, update, delete
    required Map<String, dynamic> data,
  }) {
    return into(syncQueue).insert(SyncQueueCompanion(
      tableName: Value(tableName),
      recordUuid: Value(recordUuid),
      operation: Value(operation),
      data: Value(data),
      createdAt: Value(DateTime.now()),
    ));
  }

  Future<void> markSyncCompleted(int id) {
    return (delete(syncQueue)..where((s) => s.id.equals(id))).go();
  }

  Future<void> markSyncFailed(int id, String error, {int maxRetries = 5}) {
    return (update(syncQueue)..where((s) => s.id.equals(id))).write(SyncQueueCompanion(
      retryCount: syncQueue.retryCount.plus(1),
      lastError: Value(error),
      nextRetryAt: Value(DateTime.now().add(Duration(seconds: 5 * (syncQueue.retryCount + 1)))),
    ));
  }

  Future<void> clearOldSyncedItems({int olderThanDays = 30}) {
    final cutoff = DateTime.now().subtract(Duration(days: olderThanDays));
    return (delete(syncQueue)..where((s) => s.createdAt.isSmallerThanValue(cutoff))).go();
  }
}

// ===========================================================================
// SETTINGS MODELS
// ===========================================================================

class ReceiptSettings {
  final String header;
  final String footer;
  final bool autoPrint;
  final bool showTax;
  final bool showDiscount;
  final int width;

  const ReceiptSettings({
    required this.header,
    required this.footer,
    required this.autoPrint,
    required this.showTax,
    required this.showDiscount,
    required this.width,
  });

  ReceiptSettings copyWith({
    String? header,
    String? footer,
    bool? autoPrint,
    bool? showTax,
    bool? showDiscount,
    int? width,
  }) {
    return ReceiptSettings(
      header: header ?? this.header,
      footer: footer ?? this.footer,
      autoPrint: autoPrint ?? this.autoPrint,
      showTax: showTax ?? this.showTax,
      showDiscount: showDiscount ?? this.showDiscount,
      width: width ?? this.width,
    );
  }
}

class HardwareSettings {
  final String? printerMac;
  final String printerType; // bluetooth, usb, network
  final bool cashDrawerEnabled;
  final String scannerType; // camera, bluetooth, usb

  const HardwareSettings({
    this.printerMac,
    required this.printerType,
    required this.cashDrawerEnabled,
    required this.scannerType,
  });

  HardwareSettings copyWith({
    String? printerMac,
    String? printerType,
    bool? cashDrawerEnabled,
    String? scannerType,
  }) {
    return HardwareSettings(
      printerMac: printerMac ?? this.printerMac,
      printerType: printerType ?? this.printerType,
      cashDrawerEnabled: cashDrawerEnabled ?? this.cashDrawerEnabled,
      scannerType: scannerType ?? this.scannerType,
    );
  }
}

class AppSettings {
  final bool soundEnabled;
  final bool hapticEnabled;
  final String language;
  final String currency;
  final double taxRate;
  final bool darkMode;

  const AppSettings({
    required this.soundEnabled,
    required this.hapticEnabled,
    required this.language,
    required this.currency,
    required this.taxRate,
    required this.darkMode,
  });

  AppSettings copyWith({
    bool? soundEnabled,
    bool? hapticEnabled,
    String? language,
    String? currency,
    double? taxRate,
    bool? darkMode,
  }) {
    return AppSettings(
      soundEnabled: soundEnabled ?? this.soundEnabled,
      hapticEnabled: hapticEnabled ?? this.hapticEnabled,
      language: language ?? this.language,
      currency: currency ?? this.currency,
      taxRate: taxRate ?? this.taxRate,
      darkMode: darkMode ?? this.darkMode,
    );
  }
}

class SyncQueueEntry {
  final int id;
  final String tableName;
  final String recordUuid;
  final String operation;
  final Map<String, dynamic> data;
  final int retryCount;
  final String? lastError;
  final DateTime createdAt;
  final DateTime? nextRetryAt;

  SyncQueueEntry({
    required this.id,
    required this.tableName,
    required this.recordUuid,
    required this.operation,
    required this.data,
    required this.retryCount,
    this.lastError,
    required this.createdAt,
    this.nextRetryAt,
  });
}