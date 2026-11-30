import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:connectivity_plus/connectivity.dart';
import 'package:drift/drift.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../core/constants/app_constants.dart';
import '../core/logging/app_logger.dart';
import '../core/network/connectivity_service.dart';
import '../presentation/design_system/themes/app_theme.dart';
import '../data/local/database/app_database.dart';
import '../data/local/prefs/preferences_service.dart';
import '../data/remote/supabase/supabase_service.dart';
import '../data/repositories/auth_repository_impl.dart';
import '../data/repositories/product_repository_impl.dart';
import '../data/repositories/order_repository_impl.dart';
import '../data/repositories/inventory_repository_impl.dart';
import '../data/repositories/customer_repository_impl.dart';
import '../data/repositories/settings_repository_impl.dart';
import '../data/sync/sync_service.dart';
import '../domain/repositories/receipt_settings.dart';
import '../presentation/shared/providers/theme_provider.dart';
import '../presentation/shared/routes/app_router.dart';
import '../di/hardware_providers.dart';

// =============================================================================
// CORE SERVICES
// =============================================================================

/// Logger provider
final loggerProvider = Provider<AppLogger>((ref) {
  return AppLogger();
});

/// Connectivity service
final connectivityServiceProvider = Provider<ConnectivityService>((ref) {
  return ConnectivityService.instance;
});

/// Connectivity stream
final connectivityStreamProvider = StreamProvider<bool>((ref) {
  final service = ref.watch(connectivityServiceProvider);
  return service.connectivityStream;
});

/// Is online state
final isOnlineProvider = Provider<bool>((ref) {
  return ref.watch(connectivityStreamProvider).maybeWhen(
    data: (online) => online,
    orElse: () => true,
  );
});

// =============================================================================
// STORAGE
// =============================================================================

/// SharedPreferences
final sharedPreferencesProvider = FutureProvider<SharedPreferences>((ref) async {
  return await SharedPreferences.getInstance();
});

/// Preferences Service
final preferencesServiceProvider = Provider<PreferencesService>((ref) {
  final prefs = ref.watch(sharedPreferencesProvider).value;
  if (prefs == null) {
    throw StateError('SharedPreferences not initialized');
  }
  return PreferencesService(prefs);
});

/// Secure Storage
final secureStorageProvider = Provider<FlutterSecureStorage>((ref) {
  return const FlutterSecureStorage(
    aOptions: AndroidOptions(
      encryptedSharedPreferences: true,
    ),
    iOptions: IOSOptions(
      accessibility: KeychainAccessibility.first_unlock_this_device,
    ),
  );
});

// =============================================================================
// DATABASE
// =============================================================================

/// Drift Database
final appDatabaseProvider = Provider<AppDatabase>((ref) {
  return AppDatabase();
});

/// Database migration stream (for testing)
final databaseMigrationProvider = StreamProvider<void>((ref) async* {
  final db = ref.watch(appDatabaseProvider);
  yield* db.beforeOpenStream;
});

// =============================================================================
// SUPABASE
// =============================================================================

/// Supabase Client
final supabaseClientProvider = Provider<SupabaseClient>((ref) {
  return Supabase.instance.client;
});

/// Supabase Service
final supabaseServiceProvider = Provider<SupabaseService>((ref) {
  final client = ref.watch(supabaseClientProvider);
  return SupabaseService(client);
});

// =============================================================================
// REPOSITORIES
// =============================================================================

/// Auth Repository
final authRepositoryProvider = Provider<AuthRepository>((ref) {
  final db = ref.watch(appDatabaseProvider);
  final supabase = ref.watch(supabaseServiceProvider);
  final sync = ref.watch(syncServiceProvider);
  return AuthRepositoryImpl(
    database: db,
    supabaseService: supabase,
    syncService: sync,
  );
});

/// Product Repository
final productRepositoryProvider = Provider<ProductRepository>((ref) {
  final db = ref.watch(appDatabaseProvider);
  final supabase = ref.watch(supabaseServiceProvider);
  final sync = ref.watch(syncServiceProvider);
  return ProductRepositoryImpl(
    database: db,
    supabaseService: supabase,
    syncService: sync,
  );
});

/// Order Repository
final orderRepositoryProvider = Provider<OrderRepository>((ref) {
  final db = ref.watch(appDatabaseProvider);
  final supabase = ref.watch(supabaseServiceProvider);
  final sync = ref.watch(syncServiceProvider);
  return OrderRepositoryImpl(
    database: db,
    supabaseService: supabase,
    syncService: sync,
  );
});

/// Inventory Repository
final inventoryRepositoryProvider = Provider<InventoryRepository>((ref) {
  final db = ref.watch(appDatabaseProvider);
  final supabase = ref.watch(supabaseServiceProvider);
  final sync = ref.watch(syncServiceProvider);
  return InventoryRepositoryImpl(
    database: db,
    supabaseService: supabase,
    syncService: sync,
  );
});

/// Customer Repository
final customerRepositoryProvider = Provider<CustomerRepository>((ref) {
  final db = ref.watch(appDatabaseProvider);
  final supabase = ref.watch(supabaseServiceProvider);
  final sync = ref.watch(syncServiceProvider);
  return CustomerRepositoryImpl(
    database: db,
    supabaseService: supabase,
    syncService: sync,
  );
});

/// Settings Repository
final settingsRepositoryProvider = Provider<SettingsRepository>((ref) {
  final db = ref.watch(appDatabaseProvider);
  final supabase = ref.watch(supabaseServiceProvider);
  final sync = ref.watch(syncServiceProvider);
  return SettingsRepositoryImpl(
    database: db,
    supabaseService: supabase,
    syncService: sync,
  );
});

// =============================================================================
// SYNC SERVICE
// =============================================================================

/// Sync Service
final syncServiceProvider = Provider<SyncService>((ref) {
  final supabase = ref.watch(supabaseServiceProvider);
  final db = ref.watch(appDatabaseProvider);
  final connectivity = ref.watch(connectivityServiceProvider);
  final preferences = ref.watch(preferencesServiceProvider);
  return SyncService(supabase, db, connectivity, preferences);
});

/// Sync status stream
final syncStatusProvider = StreamProvider<SyncStatus>((ref) {
  final service = ref.watch(syncServiceProvider);
  return service.statusStream;
});

// =============================================================================
// THEME & ROUTING
// =============================================================================

/// Theme Provider
final themeProvider = StateNotifierProvider<ThemeNotifier, AppTheme>((ref) {
  final prefs = ref.watch(preferencesServiceProvider);
  return ThemeNotifier(prefs);
});

/// Router Provider
final routerProvider = Provider<GoRouter>((ref) {
  final authRepository = ref.watch(authRepositoryProvider);
  return createRouter(authRepository);
});

// =============================================================================
// FEATURE PROVIDERS
// =============================================================================

/// Current User
final currentUserProvider = StreamProvider<User?>((ref) {
  final authRepo = ref.watch(authRepositoryProvider);
  return authRepo.authStateChanges;
});

/// Current User (sync)
final currentUserSyncProvider = FutureProvider<User?>((ref) async {
  final authRepo = ref.watch(authRepositoryProvider);
  return await authRepo.getCurrentUser();
});

/// Auth State
final authStateProvider = StreamProvider<AuthState>((ref) {
  final authRepo = ref.watch(authRepositoryProvider);
  return authRepo.authStateChanges.map((user) {
    if (user == null) return AuthState.unauthenticated;
    return AuthState.authenticated(user);
  });
});

// Product Providers
final productsStreamProvider = StreamProvider<List<Product>>((ref) {
  final repo = ref.watch(productRepositoryProvider);
  return repo.watchAllProducts();
});

final categoriesStreamProvider = StreamProvider<List<Category>>((ref) {
  final repo = ref.watch(productRepositoryProvider);
  return repo.watchAllCategories();
});

final productSearchProvider = FutureProvider.family<List<Product>, String>((ref, query) async {
  final repo = ref.watch(productRepositoryProvider);
  return await repo.searchProducts(query);
});

// Cart Provider
final cartProvider = StateNotifierProvider<CartNotifier, CartState>((ref) {
  final productRepo = ref.watch(productRepositoryProvider);
  final inventoryRepo = ref.watch(inventoryRepositoryProvider);
  return CartNotifier(productRepo, inventoryRepo);
});

// Order Providers
final ordersStreamProvider = StreamProvider<List<Order>>((ref) {
  final repo = ref.watch(orderRepositoryProvider);
  return repo.watchRecentOrders(limit: 50);
});

final todayOrdersProvider = FutureProvider<List<Order>>((ref) async {
  final repo = ref.watch(orderRepositoryProvider);
  return await repo.getTodayOrders();
});

// Inventory Providers
final stockLevelsStreamProvider = StreamProvider<Map<String, int>>((ref) {
  final repo = ref.watch(inventoryRepositoryProvider);
  return repo.watchStockLevels();
});

final lowStockProductsProvider = FutureProvider<List<Product>>((ref) async {
  final repo = ref.watch(inventoryRepositoryProvider);
  return await repo.getLowStockProducts();
});

// Customer Providers
final customersStreamProvider = StreamProvider<List<Customer>>((ref) {
  final repo = ref.watch(customerRepositoryProvider);
  return repo.watchAllCustomers();
});

final customerSearchProvider = FutureProvider.family<List<Customer>, String>((ref, query) async {
  final repo = ref.watch(customerRepositoryProvider);
  return await repo.searchCustomers(query);
});

// Settings Providers
final settingsProvider = FutureProvider<Map<String, dynamic>>((ref) async {
  final repo = ref.watch(settingsRepositoryProvider);
  return await repo.getAllSettings();
});

final receiptSettingsProvider = FutureProvider<ReceiptSettings>((ref) async {
  final repo = ref.watch(settingsRepositoryProvider);
  return await repo.getReceiptSettings();
});

// Hardware Providers (from hardware_providers.dart)
final bluetoothPrinterProvider = bluetoothPrinterServiceProvider;
final usbPrinterProvider = usbPrinterServiceProvider;
final networkPrinterProvider = networkPrinterServiceProvider;
final receiptPrinterProvider = receiptPrinterServiceProvider;
final barcodeScannerProvider = barcodeScannerServiceProvider;
final cashDrawerProvider = cashDrawerServiceProvider;
final hardwareManagerProvider = hardwareManagerProvider;

// Hardware State Providers
final printerProvider = StateNotifierProvider<PrinterNotifier, PrinterState>((ref) {
  return PrinterNotifier();
});

final scannerProvider = StateNotifierProvider<ScannerNotifier, ScannerState>((ref) {
  return ScannerNotifier();
});
final printerProvider = StateNotifierProvider<PrinterNotifier, PrinterState>((ref) {
  return PrinterNotifier();
});

final scannerProvider = StateNotifierProvider<ScannerNotifier, ScannerState>((ref) {
  return ScannerNotifier();
});

// =============================================================================
// UTILITY PROVIDERS
// =============================================================================

/// Format currency
final currencyFormatterProvider = Provider<CurrencyFormatter>((ref) {
  return CurrencyFormatter();
});

/// Format date/time
final dateFormatterProvider = Provider<DateFormatter>((ref) {
  return DateFormatter();
});

/// Generate order numbers
final orderNumberGeneratorProvider = Provider<OrderNumberGenerator>((ref) {
  return OrderNumberGenerator();
});

// =============================================================================
// DISPOSABLE PROVIDERS (for cleanup)
// =============================================================================

/// App lifecycle provider for cleanup
final appLifecycleProvider = Provider<AppLifecycleManager>((ref) {
  return AppLifecycleManager(ref);
});

class AppLifecycleManager {
  final Ref _ref;
  AppLifecycleManager(this._ref);

  void dispose() {
    // Cleanup any resources
    _ref.read(syncServiceProvider).dispose();
    _ref.read(printerProvider.notifier).dispose();
    _ref.read(scannerProvider.notifier).dispose();
  }
}

// =============================================================================
// SUPPORTING CLASSES
// =============================================================================

enum AuthState {
  unauthenticated,
  authenticated,
}

class CurrencyFormatter {
  String format(double amount, {String symbol = '₱', int decimals = 2}) {
    return '$symbol${amount.toStringAsFixed(decimals).replaceAllMapped(
      RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
      (match) => '${match[1]},',
    )}';
  }

  String formatCompact(double amount, {String symbol = '₱'}) {
    if (amount >= 1000000) {
      return '${symbol}${(amount / 1000000).toStringAsFixed(1)}M';
    } else if (amount >= 1000) {
      return '${symbol}${(amount / 1000).toStringAsFixed(1)}K';
    }
    return format(amount, symbol: symbol);
  }
}

class DateFormatter {
  String formatDate(DateTime date) {
    return '${date.day}/${date.month}/${date.year}';
  }

  String formatTime(DateTime date) {
    return '${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
  }

  String formatDateTime(DateTime date) {
    return '${formatDate(date)} ${formatTime(date)}';
  }

  String formatRelative(DateTime date) {
    final now = DateTime.now();
    final diff = now.difference(date);

    if (diff.inDays > 0) {
      return '${diff.inDays}d ago';
    } else if (diff.inHours > 0) {
      return '${diff.inHours}h ago';
    } else if (diff.inMinutes > 0) {
      return '${diff.inMinutes}m ago';
    }
    return 'Just now';
  }
}

class OrderNumberGenerator {
  int _counter = 0;
  DateTime? _lastDate;

  String generate() {
    final now = DateTime.now();
    final dateStr = '${now.year}${now.month.toString().padLeft(2, '0')}${now.day.toString().padLeft(2, '0')}';

    if (_lastDate != null && _lastDate!.day == now.day) {
      _counter++;
    } else {
      _counter = 1;
      _lastDate = now;
    }

    return 'ORD-$dateStr-${_counter.toString().padLeft(4, '0')}';
  }

  void reset() {
    _counter = 0;
    _lastDate = null;
  }
}

// =============================================================================
// STATE NOTIFIERS (placeholders - will be implemented in features)
// =============================================================================

class CartState {
  final List<CartItem> items;
  final double subtotal;
  final double discount;
  final double tax;
  final double total;
  final int itemCount;

  const CartState({
    this.items = const [],
    this.subtotal = 0,
    this.discount = 0,
    this.tax = 0,
    this.total = 0,
    this.itemCount = 0,
  });

  CartState copyWith({
    List<CartItem>? items,
    double? subtotal,
    double? discount,
    double? tax,
    double? total,
    int? itemCount,
  }) {
    return CartState(
      items: items ?? this.items,
      subtotal: subtotal ?? this.subtotal,
      discount: discount ?? this.discount,
      tax: tax ?? this.tax,
      total: total ?? this.total,
      itemCount: itemCount ?? this.itemCount,
    );
  }
}

class CartItem {
  final String productId;
  final String? variantId;
  final String name;
  final String? variantName;
  final int quantity;
  final double unitPrice;
  final double discount;
  final double taxRate;
  final String? imageUrl;

  const CartItem({
    required this.productId,
    this.variantId,
    required this.name,
    this.variantName,
    required this.quantity,
    required this.unitPrice,
    this.discount = 0,
    this.taxRate = 0.12,
    this.imageUrl,
  });

  double get lineTotal => (unitPrice - discount) * quantity;
  double get lineTax => lineTotal * taxRate;

  CartItem copyWith({
    int? quantity,
    double? discount,
  }) {
    return CartItem(
      productId: productId,
      variantId: variantId,
      name: name,
      variantName: variantName,
      quantity: quantity ?? this.quantity,
      unitPrice: unitPrice,
      discount: discount ?? this.discount,
      taxRate: taxRate,
      imageUrl: imageUrl,
    );
  }
}

class CartNotifier extends StateNotifier<CartState> {
  final ProductRepository _productRepo;
  final InventoryRepository _inventoryRepo;

  CartNotifier(this._productRepo, this._inventoryRepo) : super(const CartState());

  void addItem(CartItem item) {
    final existingIndex = state.items.indexWhere((i) =>
      i.productId == item.productId && i.variantId == item.variantId);

    List<CartItem> newItems;
    if (existingIndex >= 0) {
      newItems = List.from(state.items);
      newItems[existingIndex] = newItems[existingIndex].copyWith(
        quantity: newItems[existingIndex].quantity + item.quantity,
      );
    } else {
      newItems = [...state.items, item];
    }
    _recalculate(newItems);
  }

  void removeItem(String productId, String? variantId) {
    final newItems = state.items.where((i) =>
      !(i.productId == productId && i.variantId == variantId)).toList();
    _recalculate(newItems);
  }

  void updateQuantity(String productId, String? variantId, int quantity) {
    if (quantity <= 0) {
      removeItem(productId, variantId);
      return;
    }
    final newItems = state.items.map((i) {
      if (i.productId == productId && i.variantId == variantId) {
        return i.copyWith(quantity: quantity);
      }
      return i;
    }).toList();
    _recalculate(newItems);
  }

  void applyDiscount(double discount) {
    _recalculate(state.items, discount: discount);
  }

  void clear() {
    state = const CartState();
  }

  void _recalculate(List<CartItem> items, {double? discount}) {
    final subtotal = items.fold(0.0, (sum, item) => sum + item.lineTotal);
    final tax = items.fold(0.0, (sum, item) => sum + item.lineTax);
    final finalDiscount = discount ?? state.discount;
    final total = subtotal - finalDiscount + tax;
    final itemCount = items.fold(0, (sum, item) => sum + item.quantity);

    state = state.copyWith(
      items: items,
      subtotal: subtotal,
      discount: finalDiscount,
      tax: tax,
      total: total,
      itemCount: itemCount,
    );
  }
}

class SyncStatus {
  final bool isSyncing;
  final DateTime? lastSync;
  final String? error;
  final int pendingCount;

  const SyncStatus({
    this.isSyncing = false,
    this.lastSync,
    this.error,
    this.pendingCount = 0,
  });

  SyncStatus copyWith({
    bool? isSyncing,
    DateTime? lastSync,
    String? error,
    int? pendingCount,
  }) {
    return SyncStatus(
      isSyncing: isSyncing ?? this.isSyncing,
      lastSync: lastSync ?? this.lastSync,
      error: error ?? this.error,
      pendingCount: pendingCount ?? this.pendingCount,
    );
  }
}

class PrinterState {
  final bool isConnected;
  final String? deviceName;
  final String? deviceAddress;
  final PrinterType type;
  final bool isPrinting;
  final String? error;

  const PrinterState({
    this.isConnected = false,
    this.deviceName,
    this.deviceAddress,
    this.type = PrinterType.bluetooth,
    this.isPrinting = false,
    this.error,
  });

  PrinterState copyWith({
    bool? isConnected,
    String? deviceName,
    String? deviceAddress,
    PrinterType? type,
    bool? isPrinting,
    String? error,
  }) {
    return PrinterState(
      isConnected: isConnected ?? this.isConnected,
      deviceName: deviceName ?? this.deviceName,
      deviceAddress: deviceAddress ?? this.deviceAddress,
      type: type ?? this.type,
      isPrinting: isPrinting ?? this.isPrinting,
      error: error ?? this.error,
    );
  }
}

enum PrinterType {
  bluetooth,
  usb,
  network,
}

class PrinterNotifier extends StateNotifier<PrinterState> {
  PrinterNotifier() : super(const PrinterState());

  void connect(String name, String address, PrinterType type) {
    state = state.copyWith(
      isConnected: true,
      deviceName: name,
      deviceAddress: address,
      type: type,
      error: null,
    );
  }

  void disconnect() {
    state = const PrinterState();
  }

  void setPrinting(bool printing) {
    state = state.copyWith(isPrinting: printing);
  }

  void setError(String error) {
    state = state.copyWith(error: error);
  }

  void dispose() {
    // Cleanup printer connection
  }
}

class ScannerState {
  final bool isScanning;
  final String? lastScannedCode;
  final ScannerType type;
  final String? error;

  const ScannerState({
    this.isScanning = false,
    this.lastScannedCode,
    this.type = ScannerType.camera,
    this.error,
  });

  ScannerState copyWith({
    bool? isScanning,
    String? lastScannedCode,
    ScannerType? type,
    String? error,
  }) {
    return ScannerState(
      isScanning: isScanning ?? this.isScanning,
      lastScannedCode: lastScannedCode ?? this.lastScannedCode,
      type: type ?? this.type,
      error: error ?? this.error,
    );
  }
}

enum ScannerType {
  camera,
  bluetooth,
  usb,
}

class ScannerNotifier extends StateNotifier<ScannerState> {
  ScannerNotifier() : super(const ScannerState());

  void startScanning(ScannerType type) {
    state = state.copyWith(isScanning: true, type: type, error: null);
  }

  void stopScanning() {
    state = state.copyWith(isScanning: false);
  }

  void onScan(String code) {
    state = state.copyWith(lastScannedCode: code, isScanning: false);
  }

  void setError(String error) {
    state = state.copyWith(error: error, isScanning: false);
  }

  void dispose() {
    // Cleanup scanner
  }
}