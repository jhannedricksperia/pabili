import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

class SupabaseService {
  final SupabaseClient _client;
  final Uuid _uuid = const Uuid();

  SupabaseService(this._client);

  SupabaseClient get client => _client;

  // ===========================================================================
  // AUTH
  // ===========================================================================

  Future<AuthResponse> signInWithEmail(String email, String password) {
    return _client.auth.signInWithPassword(email: email, password: password);
  }

  Future<AuthResponse> signUpWithEmail(String email, String password, {Map<String, dynamic>? data}) {
    return _client.auth.signUp(email: email, password: password, data: data);
  }

  Future<void> signOut() {
    return _client.auth.signOut();
  }

  Future<void> resetPassword(String email) {
    return _client.auth.resetPasswordForEmail(email);
  }

  Future<AuthResponse> updatePassword(String password) {
    return _client.auth.updateUser(UserAttributes(password: password));
  }

  User? get currentUser => _client.auth.currentUser;

  Stream<AuthState> get authStateChanges => _client.auth.onAuthStateChange;

  // ===========================================================================
  // REALTIME SUBSCRIPTIONS
  // ===========================================================================

  RealtimeChannel subscribeToProducts({
    required void Function(List<Map<String, dynamic>>) onInsert,
    required void Function(List<Map<String, dynamic>>) onUpdate,
    required void Function(List<Map<String, dynamic>>) onDelete,
  }) {
    return _client
        .channel('products_changes')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'products',
          callback: (payload) {
            switch (payload.eventType) {
              case PostgresChangeEvent.insert:
                onInsert([payload.newRecord]);
                break;
              case PostgresChangeEvent.update:
                onUpdate([payload.newRecord]);
                break;
              case PostgresChangeEvent.delete:
                onDelete([payload.oldRecord]);
                break;
              default:
                break;
            }
          },
        )
        .subscribe();
  }

  RealtimeChannel subscribeToStockLevels({
    required void Function(List<Map<String, dynamic>>) onUpdate,
  }) {
    return _client
        .channel('stock_levels_changes')
        .onPostgresChanges(
          event: PostgresChangeEvent.update,
          schema: 'public',
          table: 'stock_levels',
          callback: (payload) {
            onUpdate([payload.newRecord]);
          },
        )
        .subscribe();
  }

  RealtimeChannel subscribeToOrders({
    required void Function(List<Map<String, dynamic>>) onInsert,
    required void Function(List<Map<String, dynamic>>) onUpdate,
  }) {
    return _client
        .channel('orders_changes')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'orders',
          callback: (payload) {
            switch (payload.eventType) {
              case PostgresChangeEvent.insert:
                onInsert([payload.newRecord]);
                break;
              case PostgresChangeEvent.update:
                onUpdate([payload.newRecord]);
                break;
              default:
                break;
            }
          },
        )
        .subscribe();
  }

  RealtimeChannel subscribeToSettings({
    required void Function(List<Map<String, dynamic>>) onUpdate,
  }) {
    return _client
        .channel('settings_changes')
        .onPostgresChanges(
          event: PostgresChangeEvent.update,
          schema: 'public',
          table: 'settings',
          callback: (payload) {
            onUpdate([payload.newRecord]);
          },
        )
        .subscribe();
  }

  void unsubscribe(RealtimeChannel channel) {
    _client.removeChannel(channel);
  }

  // ===========================================================================
  // PRODUCTS
  // ===========================================================================

  Future<List<Map<String, dynamic>>> getProducts({
    int? limit,
    int? offset,
    String? categoryId,
    String? search,
    bool? isActive,
  }) async {
    var query = _client.from('products').select('*, categories!inner(*)');

    if (isActive != null) {
      query = query.eq('is_active', isActive);
    }
    if (categoryId != null) {
      query = query.eq('category_id', categoryId);
    }
    if (search != null && search.isNotEmpty) {
      query = query.or('name.ilike.%$search%,sku.ilike.%$search%,barcode.ilike.%$search%');
    }

    query = query.order('name', ascending: true);

    if (limit != null) query = query.limit(limit);
    if (offset != null) query = query.range(offset, offset + (limit ?? 50) - 1);

    return await query;
  }

  Future<Map<String, dynamic>?> getProductById(String id) async {
    final result = await _client.from('products').select('*, categories!inner(*)').eq('id', id).single();
    return result;
  }

  Future<Map<String, dynamic>?> getProductBySku(String sku) async {
    final result = await _client.from('products').select('*, categories!inner(*)').eq('sku', sku).maybeSingle();
    return result;
  }

  Future<Map<String, dynamic>?> getProductByBarcode(String barcode) async {
    final result = await _client.from('products').select('*, categories!inner(*)').eq('barcode', barcode).maybeSingle();
    return result;
  }

  Future<Map<String, dynamic>> createProduct(Map<String, dynamic> data) async {
    final uuid = _uuid.v4();
    final payload = {
      'uuid': uuid,
      ...data,
      'created_at': DateTime.now().toIso8601String(),
      'updated_at': DateTime.now().toIso8601String(),
      'version': 1,
    };
    return await _client.from('products').insert(payload).select().single();
  }

  Future<Map<String, dynamic>> updateProduct(String id, Map<String, dynamic> data) async {
    final payload = {
      ...data,
      'updated_at': DateTime.now().toIso8601String(),
    };
    return await _client.from('products').update(payload).eq('id', id).select().single();
  }

  Future<void> deleteProduct(String id) async {
    await _client.from('products').delete().eq('id', id);
  }

  Future<List<Map<String, dynamic>>> getProductVariants(String productId) async {
    return await _client.from('product_variants').select().eq('product_id', productId).eq('is_active', true);
  }

  // ===========================================================================
  // CATEGORIES
  // ===========================================================================

  Future<List<Map<String, dynamic>>> getCategories({bool? isActive}) async {
    var query = _client.from('categories').select();
    if (isActive != null) {
      query = query.eq('is_active', isActive);
    }
    query = query.order('sort_order', ascending: true).order('name', ascending: true);
    return await query;
  }

  // ===========================================================================
  // ORDERS
  // ===========================================================================

  Future<List<Map<String, dynamic>>> getOrders({
    int? limit,
    int? offset,
    String? status,
    DateTime? startDate,
    DateTime? endDate,
    String? userId,
    String? customerId,
  }) async {
    var query = _client.from('orders').select('*, order_items(*, products(*)), payments(*), customers(*)');

    if (status != null) {
      query = query.eq('status', status);
    }
    if (startDate != null) {
      query = query.gte('created_at', startDate.toIso8601String());
    }
    if (endDate != null) {
      query = query.lte('created_at', endDate.toIso8601String());
    }
    if (userId != null) {
      query = query.eq('user_id', userId);
    }
    if (customerId != null) {
      query = query.eq('customer_id', customerId);
    }

    query = query.order('created_at', ascending: false);

    if (limit != null) query = query.limit(limit);
    if (offset != null) query = query.range(offset, offset + (limit ?? 50) - 1);

    return await query;
  }

  Future<Map<String, dynamic>?> getOrderById(String id) async {
    return await _client.from('orders').select('*, order_items(*, products(*)), payments(*), customers(*)').eq('id', id).maybeSingle();
  }

  Future<Map<String, dynamic>> createOrder(Map<String, dynamic> orderData, List<Map<String, dynamic>> items, List<Map<String, dynamic>> payments) async {
    return await _client.rpc('create_order', params: {
      'order_data': orderData,
      'items': items,
      'payments': payments,
    });
  }

  Future<void> updateOrderStatus(String id, String status, {DateTime? completedAt}) async {
    final payload = {
      'status': status,
      'updated_at': DateTime.now().toIso8601String(),
      if (completedAt != null) 'completed_at': completedAt.toIso8601String(),
    };
    await _client.from('orders').update(payload).eq('id', id);
  }

  // ===========================================================================
  // CUSTOMERS
  // ===========================================================================

  Future<List<Map<String, dynamic>>> getCustomers({
    int? limit,
    int? offset,
    String? search,
    bool? isActive,
  }) async {
    var query = _client.from('customers').select();

    if (isActive != null) {
      query = query.eq('is_active', isActive);
    }
    if (search != null && search.isNotEmpty) {
      query = query.or('name.ilike.%$search%,code.ilike.%$search%,phone.ilike.%$search%,email.ilike.%$search%');
    }

    query = query.order('name', ascending: true);

    if (limit != null) query = query.limit(limit);
    if (offset != null) query = query.range(offset, offset + (limit ?? 50) - 1);

    return await query;
  }

  Future<Map<String, dynamic>?> getCustomerById(String id) async {
    return await _client.from('customers').select().eq('id', id).maybeSingle();
  }

  Future<Map<String, dynamic>?> getCustomerByPhone(String phone) async {
    return await _client.from('customers').select().eq('phone', phone).maybeSingle();
  }

  Future<Map<String, dynamic>> createCustomer(Map<String, dynamic> data) async {
    final uuid = _uuid.v4();
    final payload = {
      'uuid': uuid,
      ...data,
      'created_at': DateTime.now().toIso8601String(),
      'updated_at': DateTime.now().toIso8601String(),
      'version': 1,
    };
    return await _client.from('customers').insert(payload).select().single();
  }

  Future<Map<String, dynamic>> updateCustomer(String id, Map<String, dynamic> data) async {
    final payload = {
      ...data,
      'updated_at': DateTime.now().toIso8601String(),
    };
    return await _client.from('customers').update(payload).eq('id', id).select().single();
  }

  // ===========================================================================
  // INVENTORY
  // ===========================================================================

  Future<List<Map<String, dynamic>>> getStockLevels() async {
    return await _client.from('stock_levels').select('*, products(*), product_variants(*)');
  }

  Future<void> adjustStockLevel(String productId, int quantity, {String? variantId}) async {
    await _client.rpc('adjust_stock', params: {
      'p_product_id': productId,
      'p_quantity': quantity,
      'p_variant_id': variantId,
    });
  }

  Future<List<Map<String, dynamic>>> getStockMovements({
    int? limit,
    String? productId,
    String? type,
    DateTime? startDate,
    DateTime? endDate,
  }) async {
    var query = _client.from('stock_movements').select('*, products(*), product_variants(*)');

    if (productId != null) {
      query = query.eq('product_id', productId);
    }
    if (type != null) {
      query = query.eq('type', type);
    }
    if (startDate != null) {
      query = query.gte('created_at', startDate.toIso8601String());
    }
    if (endDate != null) {
      query = query.lte('created_at', endDate.toIso8601String());
    }

    query = query.order('created_at', ascending: false);

    if (limit != null) query = query.limit(limit);

    return await query;
  }

  // ===========================================================================
  // SETTINGS
  // ===========================================================================

  Future<Map<String, dynamic>> getSettings() async {
    final result = await _client.from('settings').select();
    return {for (final row in result) row['key']: row['value']};
  }

  Future<void> updateSetting(String key, dynamic value) async {
    await _client.from('settings').upsert({
      'key': key,
      'value': value,
      'updated_at': DateTime.now().toIso8601String(),
    });
  }

  // ===========================================================================
  // SYNC
  // ===========================================================================

  Future<List<Map<String, dynamic>>> getPendingChanges(String table, DateTime since) async {
    return await _client
        .from(table)
        .select()
        .gte('updated_at', since.toIso8601String())
        .order('updated_at', ascending: true);
  }

  Future<void> batchUpsert(String table, List<Map<String, dynamic>> records) async {
    if (records.isEmpty) return;

    const batchSize = 100;
    for (int i = 0; i < records.length; i += batchSize) {
      final batch = records.skip(i).take(batchSize).toList();
      await _client.from(table).upsert(batch, onConflict: 'uuid');
    }
  }

  // ===========================================================================
  // STORAGE
  // ===========================================================================

  Future<String> uploadImage(String bucket, String path, List<int> bytes) async {
    await _client.storage.from(bucket).uploadBinary(path, bytes);
    return _client.storage.from(bucket).getPublicUrl(path);
  }

  Future<void> deleteImage(String bucket, String path) async {
    await _client.storage.from(bucket).remove([path]);
  }
}