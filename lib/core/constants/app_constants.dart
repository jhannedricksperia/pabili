import 'package:flutter/foundation.dart';

class AppConstants {
  // App Info
  static const String appName = 'PABILI';
  static const String appVersion = '1.0.0';
  static const String bundleId = 'com.pabili.pos';

  // Supabase (Replace with your actual values)
  static const String supabaseUrl = 'https://your-project.supabase.co';
  static const String supabaseAnonKey = 'your-anon-key-here';

  // Feature Flags
  static const bool isDebug = kDebugMode;
  static const bool enableCrashlytics = !kDebugMode;
  static const bool enableAnalytics = !kDebugMode;

  // Database
  static const String localDbName = 'pabili.db';
  static const int databaseVersion = 1;

  // Sync
  static const Duration syncInterval = Duration(seconds: 30);
  static const Duration syncRetryBaseDelay = Duration(seconds: 5);
  static const int maxSyncRetries = 5;
  static const int batchSize = 100;

  // Hardware
  static const Duration printerTimeout = Duration(seconds: 10);
  static const Duration scannerTimeout = Duration(seconds: 30);
  static const int maxReceiptWidth = 32; // characters for thermal

  // UI
  static const double defaultPadding = 16.0;
  static const double defaultRadius = 12.0;
  static const Duration animationDuration = Duration(milliseconds: 200);

  // Locale
  static const List<Locale> supportedLocales = [
    Locale('en', 'US'),
    Locale('fil', 'PH'),
    Locale('es', 'ES'),
  ];
  static const Locale defaultLocale = Locale('en', 'US');

  // Currency
  static const String defaultCurrency = 'PHP';
  static const String currencySymbol = '₱';
  static const int decimalPlaces = 2;

  // Tax
  static const double defaultTaxRate = 0.12; // 12% VAT Philippines

  // Barcode
  static const List<BarcodeFormat> supportedBarcodeFormats = [
    BarcodeFormat.ean13,
    BarcodeFormat.ean8,
    BarcodeFormat.upcA,
    BarcodeFormat.upcE,
    BarcodeFormat.code128,
    BarcodeFormat.code39,
    BarcodeFormat.qrCode,
  ];

  // Roles
  static const String roleAdmin = 'admin';
  static const String roleManager = 'manager';
  static const String roleCashier = 'cashier';
  static const String roleStaff = 'staff';

  // Order Status
  static const String orderStatusPending = 'pending';
  static const String orderStatusCompleted = 'completed';
  static const String orderStatusCancelled = 'cancelled';
  static const String orderStatusRefunded = 'refunded';
  static const String orderStatusOnHold = 'on_hold';

  // Payment Methods
  static const String paymentCash = 'cash';
  static const String paymentCard = 'card';
  static const String paymentGcash = 'gcash';
  static const String paymentMaya = 'maya';
  static const String paymentCredit = 'credit';
  static const String paymentSplit = 'split';

  // Sync Status
  static const String syncStatusPending = 'pending';
  static const String syncStatusSynced = 'synced';
  static const String syncStatusFailed = 'failed';
  static const String syncStatusConflict = 'conflict';

  // Stock Movement Types
  static const String stockIn = 'in';
  static const String stockOut = 'out';
  static const String stockAdjustment = 'adjustment';
  static const String stockTransfer = 'transfer';
  static const String stockReturn = 'return';

  // Settings Keys
  static const String keyReceiptHeader = 'receipt_header';
  static const String keyReceiptFooter = 'receipt_footer';
  static const String keyAutoPrint = 'auto_print';
  static const String keySoundEnabled = 'sound_enabled';
  static const String keyHapticEnabled = 'haptic_enabled';
  static const String keyDarkMode = 'dark_mode';
  static const String keyLanguage = 'language';
  static const String keyCurrency = 'currency';
  static const String keyTaxRate = 'tax_rate';
  static const String keyPrinterMac = 'printer_mac';
  static const String keyPrinterType = 'printer_type';
  static const String keyCashDrawerEnabled = 'cash_drawer_enabled';

  // Notifications
  static const String notificationChannelId = 'pabili_notifications';
  static const String notificationChannelName = 'PABILI Notifications';

  // WorkManager
  static const String syncTaskName = 'com.pabili.sync';
  static const String backupTaskName = 'com.pabili.backup';
}

enum BarcodeFormat {
  ean13,
  ean8,
  upcA,
  upcE,
  code128,
  code39,
  qrCode,
  dataMatrix,
  pdf417,
}

extension BarcodeFormatExtension on BarcodeFormat {
  String get value => name;
}