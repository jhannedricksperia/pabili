import 'package:drift/drift.dart';
import 'package:pabili/data/local/database/app_database.dart';
import 'package:pabili/data/local/dao/settings_dao.dart';
import 'package:pabili/data/remote/supabase/supabase_service.dart';
import 'package:pabili/data/sync/sync_service.dart';
import 'package:pabili/domain/repositories/settings_repository.dart';
import 'package:pabili/domain/value_objects/result.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'settings_repository_impl.g.dart';

@riverpod
SettingsRepository settingsRepository(SettingsRepositoryRef ref) {
  return SettingsRepositoryImpl(
    database: ref.watch(appDatabaseProvider),
    supabaseService: ref.watch(supabaseServiceProvider),
    syncService: ref.watch(syncServiceProvider),
  );
}

class SettingsRepositoryImpl implements SettingsRepository {
  final AppDatabase _database;
  final SupabaseService _supabaseService;
  final SyncService _syncService;

  SettingsRepositoryImpl({
    required AppDatabase database,
    required SupabaseService supabaseService,
    required SyncService syncService,
  })  : _database = database,
        _supabaseService = supabaseService,
        _syncService = syncService;

  SettingsDao get _settingsDao => _database.settingsDao;

  @override
  Future<Result<Setting?>> getSetting(String key) async {
    try {
      final setting = await _settingsDao.getSetting(key);
      return Success(setting);
    } catch (e, stackTrace) {
      return Failure(AppException.databaseError('Failed to get setting', e, stackTrace));
    }
  }

  @override
  Future<Result<List<Setting>>> getAllSettings() async {
    try {
      final settings = await _settingsDao.getAllSettings();
      return Success(settings);
    } catch (e, stackTrace) {
      return Failure(AppException.databaseError('Failed to get all settings', e, stackTrace));
    }
  }

  @override
  Future<Result<Setting>> setSetting(Setting setting) async {
    try {
      await _settingsDao.setSetting(setting);

      // Queue for sync if it's a syncable setting
      if (_isSyncableSetting(setting.key)) {
        await _syncService.queueOperation(
          tableName: 'settings',
          operation: SyncOperation.upsert,
          recordId: setting.key,
          payload: setting.toSupabaseJson(),
        );
      }

      return Success(setting);
    } catch (e, stackTrace) {
      return Failure(AppException.databaseError('Failed to set setting', e, stackTrace));
    }
  }

  @override
  Future<Result<void>> deleteSetting(String key) async {
    try {
      await _settingsDao.deleteSetting(key);

      if (_isSyncableSetting(key)) {
        await _syncService.queueOperation(
          tableName: 'settings',
          operation: SyncOperation.delete,
          recordId: key,
          payload: {'key': key},
        );
      }

      return const Success(null);
    } catch (e, stackTrace) {
      return Failure(AppException.databaseError('Failed to delete setting', e, stackTrace));
    }
  }

  @override
  Future<Result<AppSettings>> getAppSettings() async {
    try {
      final settings = await _settingsDao.getAllSettings();
      final map = {for (var s in settings) s.key: s.value};

      return Success(AppSettings(
        darkMode: map['dark_mode'] == 'true',
        soundEnabled: map['sound_enabled'] != 'false',
        hapticEnabled: map['haptic_enabled'] != 'false',
        language: map['language'] ?? 'en',
        currency: map['currency'] ?? 'PHP',
        autoPrintReceipt: map['auto_print_receipt'] == 'true',
        showTaxOnReceipt: map['show_tax_on_receipt'] == 'true',
        showDiscountOnReceipt: map['show_discount_on_receipt'] == 'true',
        receiptHeader: map['receipt_header'] ?? '',
        receiptFooter: map['receipt_footer'] ?? 'Thank you for your purchase!',
        receiptWidth: int.tryParse(map['receipt_width'] ?? '58') ?? 58,
        defaultTaxRate: double.tryParse(map['default_tax_rate'] ?? '0.12') ?? 0.12,
        businessName: map['business_name'] ?? 'PABILI',
        businessAddress: map['business_address'] ?? '',
        businessPhone: map['business_phone'] ?? '',
        businessEmail: map['business_email'] ?? '',
        businessTin: map['business_tin'] ?? '',
      ));
    } catch (e, stackTrace) {
      return Failure(AppException.databaseError('Failed to get app settings', e, stackTrace));
    }
  }

  @override
  Future<Result<void>> saveAppSettings(AppSettings settings) async {
    try {
      final settingsList = [
        Setting(key: 'dark_mode', value: settings.darkMode.toString()),
        Setting(key: 'sound_enabled', value: settings.soundEnabled.toString()),
        Setting(key: 'haptic_enabled', value: settings.hapticEnabled.toString()),
        Setting(key: 'language', value: settings.language),
        Setting(key: 'currency', value: settings.currency),
        Setting(key: 'auto_print_receipt', value: settings.autoPrintReceipt.toString()),
        Setting(key: 'show_tax_on_receipt', value: settings.showTaxOnReceipt.toString()),
        Setting(key: 'show_discount_on_receipt', value: settings.showDiscountOnReceipt.toString()),
        Setting(key: 'receipt_header', value: settings.receiptHeader),
        Setting(key: 'receipt_footer', value: settings.receiptFooter),
        Setting(key: 'receipt_width', value: settings.receiptWidth.toString()),
        Setting(key: 'default_tax_rate', value: settings.defaultTaxRate.toString()),
        Setting(key: 'business_name', value: settings.businessName),
        Setting(key: 'business_address', value: settings.businessAddress),
        Setting(key: 'business_phone', value: settings.businessPhone),
        Setting(key: 'business_email', value: settings.businessEmail),
        Setting(key: 'business_tin', value: settings.businessTin),
      ];

      for (final setting in settingsList) {
        await _settingsDao.setSetting(setting);
      }

      // Queue for sync
      for (final setting in settingsList) {
        if (_isSyncableSetting(setting.key)) {
          await _syncService.queueOperation(
            tableName: 'settings',
            operation: SyncOperation.upsert,
            recordId: setting.key,
            payload: setting.toSupabaseJson(),
          );
        }
      }

      return const Success(null);
    } catch (e, stackTrace) {
      return Failure(AppException.databaseError('Failed to save app settings', e, stackTrace));
    }
  }

  @override
  Future<Result<PrinterSettings>> getPrinterSettings() async {
    try {
      final settings = await _settingsDao.getAllSettings();
      final map = {for (var s in settings) s.key: s.value};

      return Success(PrinterSettings(
        connectionType: PrinterConnectionType.values.byName(map['printer_connection_type'] ?? 'bluetooth'),
        bluetoothAddress: map['printer_bluetooth_address'],
        bluetoothName: map['printer_bluetooth_name'],
        usbVendorId: int.tryParse(map['printer_usb_vendor_id'] ?? '0'),
        usbProductId: int.tryParse(map['printer_usb_product_id'] ?? '0'),
        networkIp: map['printer_network_ip'],
        networkPort: int.tryParse(map['printer_network_port'] ?? '9100'),
        paperWidth: int.tryParse(map['printer_paper_width'] ?? '58'),
        autoCut: map['printer_auto_cut'] == 'true',
        cashDrawerPin: map['printer_cash_drawer_pin'],
      ));
    } catch (e, stackTrace) {
      return Failure(AppException.databaseError('Failed to get printer settings', e, stackTrace));
    }
  }

  @override
  Future<Result<void>> savePrinterSettings(PrinterSettings settings) async {
    try {
      final settingsList = [
        Setting(key: 'printer_connection_type', value: settings.connectionType.name),
        if (settings.bluetoothAddress != null)
          Setting(key: 'printer_bluetooth_address', value: settings.bluetoothAddress!),
        if (settings.bluetoothName != null)
          Setting(key: 'printer_bluetooth_name', value: settings.bluetoothName!),
        if (settings.usbVendorId != null)
          Setting(key: 'printer_usb_vendor_id', value: settings.usbVendorId.toString()),
        if (settings.usbProductId != null)
          Setting(key: 'printer_usb_product_id', value: settings.usbProductId.toString()),
        if (settings.networkIp != null)
          Setting(key: 'printer_network_ip', value: settings.networkIp!),
        if (settings.networkPort != null)
          Setting(key: 'printer_network_port', value: settings.networkPort.toString()),
        Setting(key: 'printer_paper_width', value: settings.paperWidth.toString()),
        Setting(key: 'printer_auto_cut', value: settings.autoCut.toString()),
        if (settings.cashDrawerPin != null)
          Setting(key: 'printer_cash_drawer_pin', value: settings.cashDrawerPin!),
      ];

      for (final setting in settingsList) {
        await _settingsDao.setSetting(setting);
      }

      return const Success(null);
    } catch (e, stackTrace) {
      return Failure(AppException.databaseError('Failed to save printer settings', e, stackTrace));
    }
  }

  @override
  Future<Result<ScannerSettings>> getScannerSettings() async {
    try {
      final settings = await _settingsDao.getAllSettings();
      final map = {for (var s in settings) s.key: s.value};

      return Success(ScannerSettings(
        type: ScannerType.values.byName(map['scanner_type'] ?? 'camera'),
        bluetoothAddress: map['scanner_bluetooth_address'],
        bluetoothName: map['scanner_bluetooth_name'],
        usbVendorId: int.tryParse(map['scanner_usb_vendor_id'] ?? '0'),
        usbProductId: int.tryParse(map['scanner_usb_product_id'] ?? '0'),
        autoScan: map['scanner_auto_scan'] == 'true',
        beepEnabled: map['scanner_beep_enabled'] != 'false',
        vibrationEnabled: map['scanner_vibration_enabled'] != 'false',
      ));
    } catch (e, stackTrace) {
      return Failure(AppException.databaseError('Failed to get scanner settings', e, stackTrace));
    }
  }

  @override
  Future<Result<void>> saveScannerSettings(ScannerSettings settings) async {
    try {
      final settingsList = [
        Setting(key: 'scanner_type', value: settings.type.name),
        if (settings.bluetoothAddress != null)
          Setting(key: 'scanner_bluetooth_address', value: settings.bluetoothAddress!),
        if (settings.bluetoothName != null)
          Setting(key: 'scanner_bluetooth_name', value: settings.bluetoothName!),
        if (settings.usbVendorId != null)
          Setting(key: 'scanner_usb_vendor_id', value: settings.usbVendorId.toString()),
        if (settings.usbProductId != null)
          Setting(key: 'scanner_usb_product_id', value: settings.usbProductId.toString()),
        Setting(key: 'scanner_auto_scan', value: settings.autoScan.toString()),
        Setting(key: 'scanner_beep_enabled', value: settings.beepEnabled.toString()),
        Setting(key: 'scanner_vibration_enabled', value: settings.vibrationEnabled.toString()),
      ];

      for (final setting in settingsList) {
        await _settingsDao.setSetting(setting);
      }

      return const Success(null);
    } catch (e, stackTrace) {
      return Failure(AppException.databaseError('Failed to save scanner settings', e, stackTrace));
    }
  }

  @override
  Future<Result<SyncSettings>> getSyncSettings() async {
    try {
      final settings = await _settingsDao.getAllSettings();
      final map = {for (var s in settings) s.key: s.value};

      return Success(SyncSettings(
        autoSync: map['sync_auto'] == 'true',
        syncIntervalMinutes: int.tryParse(map['sync_interval_minutes'] ?? '15') ?? 15,
        syncOnWifiOnly: map['sync_wifi_only'] == 'true',
        syncOnChargingOnly: map['sync_charging_only'] == 'true',
        lastFullSync: map['sync_last_full'] != null ? DateTime.parse(map['sync_last_full']!) : null,
      ));
    } catch (e, stackTrace) {
      return Failure(AppException.databaseError('Failed to get sync settings', e, stackTrace));
    }
  }

  @override
  Future<Result<void>> saveSyncSettings(SyncSettings settings) async {
    try {
      final settingsList = [
        Setting(key: 'sync_auto', value: settings.autoSync.toString()),
        Setting(key: 'sync_interval_minutes', value: settings.syncIntervalMinutes.toString()),
        Setting(key: 'sync_wifi_only', value: settings.syncOnWifiOnly.toString()),
        Setting(key: 'sync_charging_only', value: settings.syncOnChargingOnly.toString()),
        if (settings.lastFullSync != null)
          Setting(key: 'sync_last_full', value: settings.lastFullSync!.toIso8601String()),
      ];

      for (final setting in settingsList) {
        await _settingsDao.setSetting(setting);
      }

      return const Success(null);
    } catch (e, stackTrace) {
      return Failure(AppException.databaseError('Failed to save sync settings', e, stackTrace));
    }
  }

  @override
  Future<Result<void>> exportData(String path) async {
    try {
      // This would export all local data to a file
      // Implementation depends on export format (JSON, CSV, etc.)
      // For now, return success
      return const Success(null);
    } catch (e, stackTrace) {
      return Failure(AppException.databaseError('Failed to export data', e, stackTrace));
    }
  }

  @override
  Future<Result<void>> importData(String path) async {
    try {
      // This would import data from a file
      // Implementation depends on import format
      return const Success(null);
    } catch (e, stackTrace) {
      return Failure(AppException.databaseError('Failed to import data', e, stackTrace));
    }
  }

  @override
  Future<Result<void>> clearAllData() async {
    try {
      await _database.deleteAllData();
      return const Success(null);
    } catch (e, stackTrace) {
      return Failure(AppException.databaseError('Failed to clear all data', e, stackTrace));
    }
  }

  @override
  Future<Result<void>> syncFromRemote() async {
    try {
      final lastSync = await _settingsDao.getSetting('settings_last_sync');
      final lastSyncTime = lastSync != null ? DateTime.parse(lastSync.value) : null;

      final response = await _supabaseService.client
          .from('settings')
          .select()
          .gte('updated_at', lastSyncTime?.toIso8601String() ?? '1970-01-01')
          .order('updated_at');

      for (final json in response) {
        final setting = Setting.fromSupabaseJson(json);
        await _settingsDao.setSetting(setting);
      }

      await _settingsDao.setSetting(
        Setting(key: 'settings_last_sync', value: DateTime.now().toIso8601String()),
      );

      return const Success(null);
    } catch (e, stackTrace) {
      return Failure(AppException.syncError('Failed to sync settings from remote', e, stackTrace));
    }
  }

  bool _isSyncableSetting(String key) {
    final syncableKeys = [
      'dark_mode',
      'sound_enabled',
      'haptic_enabled',
      'language',
      'currency',
      'auto_print_receipt',
      'show_tax_on_receipt',
      'show_discount_on_receipt',
      'receipt_header',
      'receipt_footer',
      'receipt_width',
      'default_tax_rate',
      'business_name',
      'business_address',
      'business_phone',
      'business_email',
      'business_tin',
      'printer_connection_type',
      'printer_bluetooth_address',
      'printer_bluetooth_name',
      'printer_usb_vendor_id',
      'printer_usb_product_id',
      'printer_network_ip',
      'printer_network_port',
      'printer_paper_width',
      'printer_auto_cut',
      'printer_cash_drawer_pin',
      'scanner_type',
      'scanner_bluetooth_address',
      'scanner_bluetooth_name',
      'scanner_usb_vendor_id',
      'scanner_usb_product_id',
      'scanner_auto_scan',
      'scanner_beep_enabled',
      'scanner_vibration_enabled',
      'sync_auto',
      'sync_interval_minutes',
      'sync_wifi_only',
      'sync_charging_only',
    ];
    return syncableKeys.contains(key);
  }
}

class AppSettings {
  final bool darkMode;
  final bool soundEnabled;
  final bool hapticEnabled;
  final String language;
  final String currency;
  final bool autoPrintReceipt;
  final bool showTaxOnReceipt;
  final bool showDiscountOnReceipt;
  final String receiptHeader;
  final String receiptFooter;
  final int receiptWidth;
  final double defaultTaxRate;
  final String businessName;
  final String businessAddress;
  final String businessPhone;
  final String businessEmail;
  final String businessTin;

  AppSettings({
    required this.darkMode,
    required this.soundEnabled,
    required this.hapticEnabled,
    required this.language,
    required this.currency,
    required this.autoPrintReceipt,
    required this.showTaxOnReceipt,
    required this.showDiscountOnReceipt,
    required this.receiptHeader,
    required this.receiptFooter,
    required this.receiptWidth,
    required this.defaultTaxRate,
    required this.businessName,
    required this.businessAddress,
    required this.businessPhone,
    required this.businessEmail,
    required this.businessTin,
  });
}

class PrinterSettings {
  final PrinterConnectionType connectionType;
  final String? bluetoothAddress;
  final String? bluetoothName;
  final int? usbVendorId;
  final int? usbProductId;
  final String? networkIp;
  final int? networkPort;
  final int paperWidth;
  final bool autoCut;
  final String? cashDrawerPin;

  PrinterSettings({
    required this.connectionType,
    this.bluetoothAddress,
    this.bluetoothName,
    this.usbVendorId,
    this.usbProductId,
    this.networkIp,
    this.networkPort,
    required this.paperWidth,
    required this.autoCut,
    this.cashDrawerPin,
  });
}

class ScannerSettings {
  final ScannerType type;
  final String? bluetoothAddress;
  final String? bluetoothName;
  final int? usbVendorId;
  final int? usbProductId;
  final bool autoScan;
  final bool beepEnabled;
  final bool vibrationEnabled;

  ScannerSettings({
    required this.type,
    this.bluetoothAddress,
    this.bluetoothName,
    this.usbVendorId,
    this.usbProductId,
    required this.autoScan,
    required this.beepEnabled,
    required this.vibrationEnabled,
  });
}

class SyncSettings {
  final bool autoSync;
  final int syncIntervalMinutes;
  final bool syncOnWifiOnly;
  final bool syncOnChargingOnly;
  final DateTime? lastFullSync;

  SyncSettings({
    required this.autoSync,
    required this.syncIntervalMinutes,
    required this.syncOnWifiOnly,
    required this.syncOnChargingOnly,
    this.lastFullSync,
  });
}

enum PrinterConnectionType { bluetooth, usb, network }
enum ScannerType { camera, bluetooth, usb }