import 'package:shared_preferences/shared_preferences.dart';

class PreferencesService {
  final SharedPreferences _prefs;

  PreferencesService(this._prefs);

  // Theme
  static const _darkModeKey = 'dark_mode';
  static const _themeModeKey = 'theme_mode';

  bool get darkMode => _prefs.getBool(_darkModeKey) ?? false;

  Future<void> setDarkMode(bool value) => _prefs.setBool(_darkModeKey, value);

  // Sound
  static const _soundEnabledKey = 'sound_enabled';

  bool get soundEnabled => _prefs.getBool(_soundEnabledKey) ?? true;

  Future<void> setSoundEnabled(bool value) => _prefs.setBool(_soundEnabledKey, value);

  // Haptic
  static const _hapticEnabledKey = 'haptic_enabled';

  bool get hapticEnabled => _prefs.getBool(_hapticEnabledKey) ?? true;

  Future<void> setHapticEnabled(bool value) => _prefs.setBool(_hapticEnabledKey, value);

  // Language
  static const _languageKey = 'language';

  String get language => _prefs.getString(_languageKey) ?? 'en';

  Future<void> setLanguage(String value) => _prefs.setString(_languageKey, value);

  // Currency
  static const _currencyKey = 'currency';

  String get currency => _prefs.getString(_currencyKey) ?? 'PHP';

  Future<void> setCurrency(String value) => _prefs.setString(_currencyKey, value);

  // Receipt
  static const _autoPrintKey = 'auto_print_receipt';
  static const _showTaxKey = 'show_tax_on_receipt';
  static const _showDiscountKey = 'show_discount_on_receipt';
  static const _receiptHeaderKey = 'receipt_header';
  static const _receiptFooterKey = 'receipt_footer';
  static const _receiptWidthKey = 'receipt_width';

  bool get autoPrintReceipt => _prefs.getBool(_autoPrintKey) ?? false;

  Future<void> setAutoPrintReceipt(bool value) => _prefs.setBool(_autoPrintKey, value);

  bool get showTaxOnReceipt => _prefs.getBool(_showTaxKey) ?? true;

  Future<void> setShowTaxOnReceipt(bool value) => _prefs.setBool(_showTaxKey, value);

  bool get showDiscountOnReceipt => _prefs.getBool(_showDiscountKey) ?? true;

  Future<void> setShowDiscountOnReceipt(bool value) => _prefs.setBool(_showDiscountKey, value);

  String get receiptHeader => _prefs.getString(_receiptHeaderKey) ?? '';

  Future<void> setReceiptHeader(String value) => _prefs.setString(_receiptHeaderKey, value);

  String get receiptFooter => _prefs.getString(_receiptFooterKey) ?? 'Thank you!';

  Future<void> setReceiptFooter(String value) => _prefs.setString(_receiptFooterKey, value);

  int get receiptWidth => _prefs.getInt(_receiptWidthKey) ?? 58;

  Future<void> setReceiptWidth(int value) => _prefs.setInt(_receiptWidthKey, value);

  // Tax
  static const _taxRateKey = 'default_tax_rate';

  double get defaultTaxRate => _prefs.getDouble(_taxRateKey) ?? 0.12;

  Future<void> setDefaultTaxRate(double value) => _prefs.setDouble(_taxRateKey, value);

  // Business
  static const _businessNameKey = 'business_name';
  static const _businessAddressKey = 'business_address';
  static const _businessPhoneKey = 'business_phone';
  static const _businessEmailKey = 'business_email';
  static const _businessTinKey = 'business_tin';

  String get businessName => _prefs.getString(_businessNameKey) ?? 'PABILI';

  Future<void> setBusinessName(String value) => _prefs.setString(_businessNameKey, value);

  String get businessAddress => _prefs.getString(_businessAddressKey) ?? '';

  Future<void> setBusinessAddress(String value) => _prefs.setString(_businessAddressKey, value);

  String get businessPhone => _prefs.getString(_businessPhoneKey) ?? '';

  Future<void> setBusinessPhone(String value) => _prefs.setString(_businessPhoneKey, value);

  String get businessEmail => _prefs.getString(_businessEmailKey) ?? '';

  Future<void> setBusinessEmail(String value) => _prefs.setString(_businessEmailKey, value);

  String get businessTin => _prefs.getString(_businessTinKey) ?? '';

  Future<void> setBusinessTin(String value) => _prefs.setString(_businessTinKey, value);

  // Printer
  static const _printerTypeKey = 'printer_connection_type';
  static const _printerBluetoothAddressKey = 'printer_bluetooth_address';
  static const _printerBluetoothNameKey = 'printer_bluetooth_name';
  static const _printerUsbVendorIdKey = 'printer_usb_vendor_id';
  static const _printerUsbProductIdKey = 'printer_usb_product_id';
  static const _printerNetworkIpKey = 'printer_network_ip';
  static const _printerNetworkPortKey = 'printer_network_port';
  static const _printerPaperWidthKey = 'printer_paper_width';
  static const _printerAutoCutKey = 'printer_auto_cut';
  static const _printerCashDrawerPinKey = 'printer_cash_drawer_pin';

  String get printerConnectionType => _prefs.getString(_printerTypeKey) ?? 'bluetooth';

  Future<void> setPrinterConnectionType(String value) => _prefs.setString(_printerTypeKey, value);

  String? get printerBluetoothAddress => _prefs.getString(_printerBluetoothAddressKey);

  Future<void> setPrinterBluetoothAddress(String? value) {
    if (value == null) {
      return _prefs.remove(_printerBluetoothAddressKey);
    }
    return _prefs.setString(_printerBluetoothAddressKey, value);
  }

  String? get printerBluetoothName => _prefs.getString(_printerBluetoothNameKey);

  Future<void> setPrinterBluetoothName(String? value) {
    if (value == null) {
      return _prefs.remove(_printerBluetoothNameKey);
    }
    return _prefs.setString(_printerBluetoothNameKey, value);
  }

  int? get printerUsbVendorId => _prefs.getInt(_printerUsbVendorIdKey);

  Future<void> setPrinterUsbVendorId(int? value) {
    if (value == null) {
      return _prefs.remove(_printerUsbVendorIdKey);
    }
    return _prefs.setInt(_printerUsbVendorIdKey, value);
  }

  int? get printerUsbProductId => _prefs.getInt(_printerUsbProductIdKey);

  Future<void> setPrinterUsbProductId(int? value) {
    if (value == null) {
      return _prefs.remove(_printerUsbProductIdKey);
    }
    return _prefs.setInt(_printerUsbProductIdKey, value);
  }

  String? get printerNetworkIp => _prefs.getString(_printerNetworkIpKey);

  Future<void> setPrinterNetworkIp(String? value) {
    if (value == null) {
      return _prefs.remove(_printerNetworkIpKey);
    }
    return _prefs.setString(_printerNetworkIpKey, value);
  }

  int? get printerNetworkPort => _prefs.getInt(_printerNetworkPortKey);

  Future<void> setPrinterNetworkPort(int? value) {
    if (value == null) {
      return _prefs.remove(_printerNetworkPortKey);
    }
    return _prefs.setInt(_printerNetworkPortKey, value);
  }

  int get printerPaperWidth => _prefs.getInt(_printerPaperWidthKey) ?? 58;

  Future<void> setPrinterPaperWidth(int value) => _prefs.setInt(_printerPaperWidthKey, value);

  bool get printerAutoCut => _prefs.getBool(_printerAutoCutKey) ?? true;

  Future<void> setPrinterAutoCut(bool value) => _prefs.setBool(_printerAutoCutKey, value);

  String? get printerCashDrawerPin => _prefs.getString(_printerCashDrawerPinKey);

  Future<void> setPrinterCashDrawerPin(String? value) {
    if (value == null) {
      return _prefs.remove(_printerCashDrawerPinKey);
    }
    return _prefs.setString(_printerCashDrawerPinKey, value);
  }

  // Scanner
  static const _scannerTypeKey = 'scanner_type';
  static const _scannerBluetoothAddressKey = 'scanner_bluetooth_address';
  static const _scannerBluetoothNameKey = 'scanner_bluetooth_name';
  static const _scannerUsbVendorIdKey = 'scanner_usb_vendor_id';
  static const _scannerUsbProductIdKey = 'scanner_usb_product_id';
  static const _scannerAutoScanKey = 'scanner_auto_scan';
  static const _scannerBeepEnabledKey = 'scanner_beep_enabled';
  static const _scannerVibrationEnabledKey = 'scanner_vibration_enabled';

  String get scannerType => _prefs.getString(_scannerTypeKey) ?? 'camera';

  Future<void> setScannerType(String value) => _prefs.setString(_scannerTypeKey, value);

  String? get scannerBluetoothAddress => _prefs.getString(_scannerBluetoothAddressKey);

  Future<void> setScannerBluetoothAddress(String? value) {
    if (value == null) {
      return _prefs.remove(_scannerBluetoothAddressKey);
    }
    return _prefs.setString(_scannerBluetoothAddressKey, value);
  }

  String? get scannerBluetoothName => _prefs.getString(_scannerBluetoothNameKey);

  Future<void> setScannerBluetoothName(String? value) {
    if (value == null) {
      return _prefs.remove(_scannerBluetoothNameKey);
    }
    return _prefs.setString(_scannerBluetoothNameKey, value);
  }

  int? get scannerUsbVendorId => _prefs.getInt(_scannerUsbVendorIdKey);

  Future<void> setScannerUsbVendorId(int? value) {
    if (value == null) {
      return _prefs.remove(_scannerUsbVendorIdKey);
    }
    return _prefs.setInt(_scannerUsbVendorIdKey, value);
  }

  int? get scannerUsbProductId => _prefs.getInt(_scannerUsbProductIdKey);

  Future<void> setScannerUsbProductId(int? value) {
    if (value == null) {
      return _prefs.remove(_scannerUsbProductIdKey);
    }
    return _prefs.setInt(_scannerUsbProductIdKey, value);
  }

  bool get scannerAutoScan => _prefs.getBool(_scannerAutoScanKey) ?? false;

  Future<void> setScannerAutoScan(bool value) => _prefs.setBool(_scannerAutoScanKey, value);

  bool get scannerBeepEnabled => _prefs.getBool(_scannerBeepEnabledKey) ?? true;

  Future<void> setScannerBeepEnabled(bool value) => _prefs.setBool(_scannerBeepEnabledKey, value);

  bool get scannerVibrationEnabled => _prefs.getBool(_scannerVibrationEnabledKey) ?? true;

  Future<void> setScannerVibrationEnabled(bool value) => _prefs.setBool(_scannerVibrationEnabledKey, value);

  // Sync
  static const _syncAutoKey = 'sync_auto';
  static const _syncIntervalKey = 'sync_interval_minutes';
  static const _syncWifiOnlyKey = 'sync_wifi_only';
  static const _syncChargingOnlyKey = 'sync_charging_only';
  static const _syncLastFullKey = 'sync_last_full';

  bool get syncAuto => _prefs.getBool(_syncAutoKey) ?? true;

  Future<void> setSyncAuto(bool value) => _prefs.setBool(_syncAutoKey, value);

  int get syncIntervalMinutes => _prefs.getInt(_syncIntervalKey) ?? 15;

  Future<void> setSyncIntervalMinutes(int value) => _prefs.setInt(_syncIntervalKey, value);

  bool get syncWifiOnly => _prefs.getBool(_syncWifiOnlyKey) ?? false;

  Future<void> setSyncWifiOnly(bool value) => _prefs.setBool(_syncWifiOnlyKey, value);

  bool get syncChargingOnly => _prefs.getBool(_syncChargingOnlyKey) ?? false;

  Future<void> setSyncChargingOnly(bool value) => _prefs.setBool(_syncChargingOnlyKey, value);

  DateTime? get syncLastFull {
    final value = _prefs.getString(_syncLastFullKey);
    if (value == null) return null;
    return DateTime.parse(value);
  }

  Future<void> setSyncLastFull(DateTime? value) {
    if (value == null) {
      return _prefs.remove(_syncLastFullKey);
    }
    return _prefs.setString(_syncLastFullKey, value.toIso8601String());
  }

  // User session
  static const _lastUserIdKey = 'last_logged_in_user_id';
  static const _pinEnabledKey = 'pin_enabled';
  static const _pinHashKey = 'pin_hash';
  static const _biometricEnabledKey = 'biometric_enabled';

  String? get lastLoggedInUserId => _prefs.getString(_lastUserIdKey);

  Future<void> setLastLoggedInUserId(String? value) {
    if (value == null) {
      return _prefs.remove(_lastUserIdKey);
    }
    return _prefs.setString(_lastUserIdKey, value);
  }

  bool get pinEnabled => _prefs.getBool(_pinEnabledKey) ?? false;

  Future<void> setPinEnabled(bool value) => _prefs.setBool(_pinEnabledKey, value);

  String? get pinHash => _prefs.getString(_pinHashKey);

  Future<void> setPinHash(String? value) {
    if (value == null) {
      return _prefs.remove(_pinHashKey);
    }
    return _prefs.setString(_pinHashKey, value);
  }

  bool get biometricEnabled => _prefs.getBool(_biometricEnabledKey) ?? false;

  Future<void> setBiometricEnabled(bool value) => _prefs.setBool(_biometricEnabledKey, value);

  // Shift/Register
  static const _currentShiftIdKey = 'current_shift_id';
  static const _currentRegisterIdKey = 'current_register_id';

  String? get currentShiftId => _prefs.getString(_currentShiftIdKey);

  Future<void> setCurrentShiftId(String? value) {
    if (value == null) {
      return _prefs.remove(_currentShiftIdKey);
    }
    return _prefs.setString(_currentShiftIdKey, value);
  }

  String? get currentRegisterId => _prefs.getString(_currentRegisterIdKey);

  Future<void> setCurrentRegisterId(String? value) {
    if (value == null) {
      return _prefs.remove(_currentRegisterIdKey);
    }
    return _prefs.setString(_currentRegisterIdKey, value);
  }

  // Clear all
  Future<void> clearAll() => _prefs.clear();
}