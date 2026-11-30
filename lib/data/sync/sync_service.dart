import 'dart:async';
import 'package:drift/drift.dart';
import '../../core/constants/app_constants.dart';
import '../../core/logging/app_logger.dart';
import '../../core/network/connectivity_service.dart';
import '../../data/local/database/app_database.dart';
import '../../data/remote/supabase/supabase_service.dart';
import '../../data/local/prefs/preferences_service.dart';

class SyncService {
  final SupabaseService _supabase;
  final AppDatabase _db;
  final ConnectivityService _connectivity;
  final PreferencesService _prefs;

  Timer? _syncTimer;
  final _statusController = StreamController<SyncStatus>.broadcast();
  bool _isSyncing = false;
  int _consecutiveFailures = 0;

  Stream<SyncStatus> get statusStream => _statusController.stream;

  SyncStatus get currentStatus => SyncStatus(
    isSyncing: _isSyncing,
    lastSync: _prefs.lastSyncTime,
    error: _consecutiveFailures > 0 ? 'Sync failed ($_consecutiveFailures retries)' : null,
    pendingCount: 0, // Would need to query
  );

  SyncService(this._supabase, this._db, this._connectivity, this._prefs);

  Future<void> initialize() async {
    // Listen for connectivity changes
    _connectivity.connectivityStream.listen((online) {
      if (online && !_isSyncing) {
        _triggerSync();
      }
    });

    // Start periodic sync
    _startPeriodicSync();

    // Initial sync
    if (_connectivity.isOnline) {
      _triggerSync();
    }
  }

  void _startPeriodicSync() {
    _syncTimer?.cancel();
    _syncTimer = Timer.periodic(AppConstants.syncInterval, (_) {
      if (_connectivity.isOnline && !_isSyncing) {
        _triggerSync();
      }
    });
  }

  Future<void> _triggerSync() async {
    if (_isSyncing || !_connectivity.isOnline) return;
    _isSyncing = true;
    _emitStatus();

    try {
      await _performFullSync();
      _consecutiveFailures = 0;
      _prefs.lastSyncTime = DateTime.now();
      AppLogger.sync('Full sync completed successfully');
    } catch (e, st) {
      _consecutiveFailures++;
      AppLogger.error('Sync failed', error: e, stackTrace: st, tag: 'Sync');
      _emitStatus(error: e.toString());

      // Schedule retry with exponential backoff
      final delay = AppConstants.syncRetryBaseDelay * (2 << _consecutiveFailures.clamp(0, 4));
      Timer(delay, () {
        if (_connectivity.isOnline) _triggerSync();
      });
    } finally {
      _isSyncing = false;
      _emitStatus();
    }
  }

  Future<void> _performFullSync() async {
    // 1. Push local changes
    await _pushLocalChanges();

    // 2. Pull remote changes
    await _pullRemoteChanges();

    // 3. Clean up old sync queue items
    await _db.settingsDao.clearOldSyncedItems();
  }

  Future<void> _pushLocalChanges() async {
    final pendingItems = await _db.settingsDao.getPendingSyncItems(limit: AppConstants.batchSize);

    for (final item in pendingItems) {
      try {
        await _pushItem(item);
        await _db.settingsDao.markSyncCompleted(item.id);
      } catch (e) {
        await _db.settingsDao.markSyncFailed(item.id, e.toString());
        if (_consecutiveFailures >= AppConstants.maxSyncRetries) {
          rethrow;
        }
      }
    }
  }

  Future<void> _pushItem(SyncQueueEntry item) async {
    switch (item.tableName) {
      case 'products':
        await _supabase.client.from('products').upsert(item.data, onConflict: 'uuid');
        break;
      case 'product_variants':
        await _supabase.client.from('product_variants').upsert(item.data, onConflict: 'uuid');
        break;
      case 'categories':
        await _supabase.client.from('categories').upsert(item.data, onConflict: 'uuid');
        break;
      case 'orders':
        await _supabase.client.from('orders').upsert(item.data, onConflict: 'uuid');
        break;
      case 'order_items':
        await _supabase.client.from('order_items').upsert(item.data, onConflict: 'uuid');
        break;
      case 'payments':
        await _supabase.client.from('payments').upsert(item.data, onConflict: 'uuid');
        break;
      case 'customers':
        await _supabase.client.from('customers').upsert(item.data, onConflict: 'uuid');
        break;
      case 'customer_transactions':
        await _supabase.client.from('customer_transactions').upsert(item.data, onConflict: 'uuid');
        break;
      case 'stock_movements':
        await _supabase.client.from('stock_movements').upsert(item.data, onConflict: 'uuid');
        break;
      case 'settings':
        await _supabase.client.from('settings').upsert(item.data, onConflict: 'key');
        break;
      case 'users':
        await _supabase.client.from('profiles').upsert(item.data, onConflict: 'uuid');
        break;
      case 'shifts':
        await _supabase.client.from('shifts').upsert(item.data, onConflict: 'uuid');
        break;
    }
  }

  Future<void> _pullRemoteChanges() async {
    final lastSync = _prefs.lastSyncTime ?? DateTime.now().subtract(const Duration(days: 30));

    // Pull in parallel
    await Future.wait([
      _pullTable('products', lastSync),
      _pullTable('product_variants', lastSync),
      _pullTable('categories', lastSync),
      _pullTable('customers', lastSync),
      _pullTable('settings', lastSync),
    ]);
  }

  Future<void> _pullTable(String table, DateTime since) async {
    try {
      final changes = await _supabase.getPendingChanges(table, since);
      if (changes.isEmpty) return;

      await _db.transaction(() async {
        for (final record in changes) {
          await _upsertLocalRecord(table, record);
        }
      });
    } catch (e) {
      AppLogger.error('Failed to pull $table', error: e, tag: 'Sync');
    }
  }

  Future<void> _upsertLocalRecord(String table, Map<String, dynamic> record) async {
    // This would use the DAOs to upsert records
    // Implementation depends on table
  }

  void _emitStatus({String? error}) {
    _statusController.add(SyncStatus(
      isSyncing: _isSyncing,
      lastSync: _prefs.lastSyncTime,
      error: error,
      pendingCount: 0,
    ));
  }

  Future<void> forceSync() async {
    if (!_connectivity.isOnline) {
      throw NoConnectionException();
    }
    await _triggerSync();
  }

  void dispose() {
    _syncTimer?.cancel();
    _statusController.close();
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