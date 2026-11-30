import 'package:pabili/data/local/database/app_database.dart';
import 'package:pabili/domain/value_objects/result.dart';

abstract class SettingsRepository {
  Future<Result<Setting?>> getSetting(String key);

  Future<Result<List<Setting>>> getAllSettings();

  Future<Result<Setting>> setSetting(Setting setting);

  Future<Result<void>> deleteSetting(String key);

  Future<Result<AppSettings>> getAppSettings();

  Future<Result<void>> saveAppSettings(AppSettings settings);

  Future<Result<PrinterSettings>> getPrinterSettings();

  Future<Result<void>> savePrinterSettings(PrinterSettings settings);

  Future<Result<ScannerSettings>> getScannerSettings();

  Future<Result<void>> saveScannerSettings(ScannerSettings settings);

  Future<Result<SyncSettings>> getSyncSettings();

  Future<Result<void>> saveSyncSettings(SyncSettings settings);

  Future<Result<void>> exportData(String path);

  Future<Result<void>> importData(String path);

  Future<Result<void>> clearAllData();

  Future<Result<void>> syncFromRemote();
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