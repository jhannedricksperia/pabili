---
name: sqlite-offline-database
description: SQLite for offline-first mobile apps, synchronization strategies, conflict resolution, and performance
---

# SQLite Offline Database Skill

## Purpose
Patterns for building offline-first mobile applications with SQLite — local storage, sync engine, conflict resolution, and data consistency.

## Architecture

### Local-First Approach
```
┌─────────────────────────────────────────────────────────────┐
│                      MOBILE APP                             │
├─────────────────────────────────────────────────────────────┤
│  UI Layer                                                   │
│       │                                                     │
│       ▼                                                     │
│  Repository (Rx/LiveData/Flow)                              │
│       │                                                     │
│       ▼                                                     │
│  ┌─────────────┐    ┌─────────────┐    ┌─────────────┐     │
│  │   Local     │    │   Sync      │    │   Remote    │     │
│  │   Database  │◀──▶│   Engine    │◀──▶│   API       │     │
│  │  (SQLite)   │    │             │    │             │     │
│  └─────────────┘    └─────────────┘    └─────────────┘     │
└─────────────────────────────────────────────────────────────┘
```

### Database Schema (Room/Android)
```kotlin
// Entity with sync metadata
@Entity(
    tableName = "orders",
    indices = [
        Index("customerId"),
        Index("status"),
        Index("createdAt"),
        Index(value = ["serverId"], unique = true),
    ]
)
data class OrderEntity(
    @PrimaryKey(autoGenerate = true) val id: Long = 0,        // Local PK
    @ColumnInfo(name = "server_id") val serverId: String? = null,  // Remote PK
    @ColumnInfo(name = "customer_id") val customerId: Long,
    val status: String,
    @ColumnInfo(name = "total_amount") val totalAmount: Long,
    @ColumnInfo(name = "created_at") val createdAt: Long,
    @ColumnInfo(name = "updated_at") val updatedAt: Long,
    @ColumnInfo(name = "sync_status") val syncStatus: Int = SyncStatus.PENDING_UPLOAD,
    @ColumnInfo(name = "version") val version: Int = 1,       // Optimistic locking
    @ColumnInfo(name = "last_synced_at") val lastSyncedAt: Long = 0,
    @ColumnInfo(name = "is_deleted") val isDeleted: Boolean = false,
)

enum class SyncStatus {
    SYNCED(0), PENDING_UPLOAD(1), PENDING_DOWNLOAD(2), CONFLICT(3), ERROR(4)
}
```

### DAO with Sync Operations
```kotlin
@Dao
interface OrderDao {
    @Insert(onConflict = OnConflictStrategy.REPLACE)
    suspend fun insertAll(orders: List<OrderEntity>): List<Long>
    
    @Update
    suspend fun updateAll(orders: List<OrderEntity>): Int
    
    @Query("SELECT * FROM orders WHERE serverId = :serverId")
    suspend fun findByServerId(serverId: String): OrderEntity?
    
    @Query("SELECT * FROM orders WHERE syncStatus = :status")
    suspend fun findBySyncStatus(status: SyncStatus): List<OrderEntity>
    
    @Query("""
        SELECT * FROM orders 
        WHERE customerId = :customerId 
        AND isDeleted = 0
        ORDER BY createdAt DESC
        LIMIT :limit OFFSET :offset
    """)
    fun getOrdersByCustomer(customerId: Long, limit: Int, offset: Int): Flow<PagingSource.LoadResult<Int, OrderEntity>>
    
    // Conflict resolution
    @Query("""
        UPDATE orders SET 
            status = :serverStatus,
            totalAmount = :serverTotal,
            version = :serverVersion,
            syncStatus = :newSyncStatus,
            lastSyncedAt = :now
        WHERE serverId = :serverId
    """)
    suspend fun resolveConflict(
        serverId: String,
        serverStatus: String,
        serverTotal: Long,
        serverVersion: Int,
        newSyncStatus: SyncStatus,
        now: Long
    ): Int
}
```

## Sync Engine

### Sync Strategy: Timestamp-Based
```kotlin
class SyncEngine @Inject constructor(
    private val api: ApiService,
    private val orderDao: OrderDao,
    private val customerDao: CustomerDao,
    private val syncMetadataDao: SyncMetadataDao,
) {
    
    private val SYNC_BATCH_SIZE = 100
    
    suspend fun fullSync(): Result<SyncResult> {
        return try {
            // 1. Get last sync timestamps
            val lastOrderSync = syncMetadataDao.getLastSync("orders") ?: 0
            val lastCustomerSync = syncMetadataDao.getLastSync("customers") ?: 0
            
            // 2. Download changes from server
            val orderChanges = downloadOrderChanges(lastOrderSync)
            val customerChanges = downloadCustomerChanges(lastCustomerSync)
            
            // 3. Upload local changes
            uploadPendingChanges()
            
            // 4. Update sync timestamps
            syncMetadataDao.updateLastSync("orders", System.currentTimeMillis())
            syncMetadataDao.updateLastSync("customers", System.currentTimeMillis())
            
            Result.success(SyncResult(
                downloadedOrders = orderChanges.size,
                downloadedCustomers = customerChanges.size,
            ))
        } catch (e: Exception) {
            Result.failure(e)
        }
    }
    
    private suspend fun downloadOrderChanges(since: Long): List<OrderEntity> {
        var allOrders = mutableListOf<OrderEntity>()
        var page = 1
        var hasMore = true
        
        while (hasMore) {
            val response = api.getOrders(since, page, SYNC_BATCH_SIZE).await()
            
            if (response.isSuccessful) {
                val orders = response.body()?.data?.map { it.toEntity() } ?: emptyList()
                allOrders.addAll(orders)
                
                if (orders.size < SYNC_BATCH_SIZE) hasMore = false
                page++
            } else {
                hasMore = false
            }
        }
        
        // Upsert with conflict handling
        allOrders.forEach { order ->
            val existing = orderDao.findByServerId(order.serverId!!)
            if (existing != null) {
                // Merge strategy: server wins for confirmed orders
                val merged = mergeOrder(existing, order)
                orderDao.updateAll(listOf(merged))
            } else {
                orderDao.insertAll(listOf(order))
            }
        }
        
        return allOrders
    }
}
```

### Sync Strategy: Event-Based (CDC)
```kotlin
// Server sends events via WebSocket/push
class RealtimeSyncManager @Inject constructor(
    private val webSocket: SyncWebSocket,
    private val orderDao: OrderDao,
) {
    fun start() {
        webSocket.connect()
        webSocket.messages.collect { message ->
            when (message.type) {
                "ORDER_CREATED" -> handleCreate(message.payload)
                "ORDER_UPDATED" -> handleUpdate(message.payload)
                "ORDER_DELETED" -> handleDelete(message.payload)
            }
        }
    }
    
    private suspend fun handleUpdate(payload: JsonObject) {
        val serverOrder = payload.toOrder()
        val localOrder = orderDao.findByServerId(serverOrder.serverId!!)
        
        if (localOrder != null) {
            // Check for local changes
            if (localOrder.syncStatus == SyncStatus.PENDING_UPLOAD) {
                // CONFLICT: Both local and server changed
                val resolved = resolveConflict(localOrder, serverOrder)
                orderDao.updateAll(listOf(resolved))
            } else {
                // No local changes, apply server update
                orderDao.updateAll(listOf(serverOrder.copy(
                    syncStatus = SyncStatus.SYNCED,
                    lastSyncedAt = System.currentTimeMillis()
                )))
            }
        }
    }
}
```

## Conflict Resolution

### Strategies
```kotlin
sealed class ConflictStrategy {
    object ServerWins : ConflictStrategy()
    object ClientWins : ConflictStrategy()
    data class Merge(val merger: (Local, Remote) -> Merged) : ConflictStrategy()
    data class Custom(val resolver: (Local, Remote) -> Resolution) : ConflictStrategy()
}

class ConflictResolver {
    fun resolve(
        local: OrderEntity,
        remote: OrderEntity,
        strategy: ConflictStrategy
    ): OrderEntity = when (strategy) {
        is ConflictStrategy.ServerWins -> remote.copy(
            syncStatus = SyncStatus.SYNCED,
            lastSyncedAt = System.currentTimeMillis()
        )
        
        is ConflictStrategy.ClientWins -> local.copy(
            syncStatus = SyncStatus.PENDING_UPLOAD,
            version = remote.version + 1
        )
        
        is ConflictStrategy.Merge -> strategy.merger(local, remote).toEntity()
        
        is ConflictStrategy.Custom -> strategy.resolver(local, remote).toEntity()
    }
    
    // Business logic merge for orders
    fun mergeOrders(local: OrderEntity, remote: OrderEntity): OrderEntity {
        return when {
            // Server confirmed, local pending → server wins
            remote.status == "confirmed" && local.status == "pending" -> remote
            
            // Local has higher version (user edited after last sync)
            local.version > remote.version -> local.copy(
                version = remote.version + 1,
                syncStatus = SyncStatus.PENDING_UPLOAD
            )
            
            // Otherwise server wins but preserve local uncommitted changes
            else -> remote.copy(
                notes = local.notes, // Preserve local notes
                syncStatus = SyncStatus.SYNCED,
                lastSyncedAt = System.currentTimeMillis()
            )
        }
    }
}
```

### Optimistic Locking
```kotlin
// Server-side validation
@PUT("/orders/{id}")
suspend fun updateOrder(
    @Path("id") id: String,
    @Header("If-Match") version: Int,
    @Body order: OrderRequest
): Response<OrderResponse>

// Client-side
suspend fun uploadOrder(order: OrderEntity): Result<Unit> {
    val response = api.updateOrder(
        id = order.serverId!!,
        version = order.version,
        body = order.toRequest()
    ).await()
    
    return when {
        response.isSuccessful -> {
            val updated = response.body()!!
            orderDao.updateAll(listOf(order.copy(
                version = updated.version,
                syncStatus = SyncStatus.SYNCED,
                lastSyncedAt = System.currentTimeMillis(),
                totalAmount = updated.totalAmount,
                status = updated.status,
            )))
            Result.success(Unit)
        }
        response.code() == 409 -> { // Conflict
            val serverVersion = response.headers()["ETag"]?.toInt() ?: order.version
            orderDao.updateAll(listOf(order.copy(
                syncStatus = SyncStatus.CONFLICT,
                version = serverVersion
            )))
            Result.failure(ConflictException("Version mismatch"))
        }
        else -> Result.failure(HttpException(response))
    }
}
```

## Offline Queue

### Operation Queue
```kotlin
@Entity(tableName = "sync_queue")
data class SyncQueueItem(
    @PrimaryKey(autoGenerate = true) val id: Long = 0,
    val entityType: String,  // "ORDER", "CUSTOMER", "PAYMENT"
    val entityServerId: String,
    val operation: String,   // "CREATE", "UPDATE", "DELETE"
    val payload: String,     // JSON
    val retryCount: Int = 0,
    val createdAt: Long = System.currentTimeMillis(),
    val lastAttemptAt: Long = 0,
)

class OfflineQueue @Inject constructor(
    private val queueDao: SyncQueueDao,
    private val api: ApiService,
) {
    suspend fun enqueue(type: String, serverId: String, op: String, payload: Any) {
        queueDao.insert(SyncQueueItem(
            entityType = type,
            entityServerId = serverId,
            operation = op,
            payload = json.encodeToString(payload)
        ))
    }
    
    suspend fun processQueue(): Int {
        val items = queueDao.getPending(limit = 50)
        var processed = 0
        
        for (item in items) {
            try {
                when (item.operation) {
                    "CREATE" -> api.create(item.entityType, item.payload).await()
                    "UPDATE" -> api.update(item.entityServerId, item.payload).await()
                    "DELETE" -> api.delete(item.entityServerId).await()
                }
                queueDao.delete(item)
                processed++
            } catch (e: Exception) {
                queueDao.incrementRetry(item.id)
                if (item.retryCount >= 5) {
                    queueDao.moveToDeadLetter(item.id, e.message)
                }
            }
        }
        return processed
    }
}
```

## Performance Optimization

### Connection Pooling
```kotlin
// Room database config
Room.databaseBuilder(context, AppDatabase::class.java, "app.db")
    .setJournalMode(JournalMode.WAL)  // Better concurrency
    .setAutoCloseTimeout(30_000)      // Keep open for 30s
    .addCallback(object : RoomDatabase.Callback() {
        override fun onOpen(db: SupportSQLiteDatabase) {
            // Enable WAL mode
            db.execSQL("PRAGMA journal_mode = WAL")
            // Increase cache size
            db.execSQL("PRAGMA cache_size = -32768") // 32MB
            // Faster sync (slight durability tradeoff)
            db.execSQL("PRAGMA synchronous = NORMAL")
            // Memory mapping
            db.execSQL("PRAGMA mmap_size = 268435456") // 256MB
        }
    })
    .build()
```

### Query Optimization
```kotlin
@Dao
interface OrderDao {
    // Use LIMIT for pagination
    @Query("SELECT * FROM orders WHERE customerId = :id ORDER BY createdAt DESC LIMIT :limit")
    suspend fun getRecentOrders(id: Long, limit: Int): List<OrderEntity>
    
    // Avoid SELECT * in large tables
    @Query("SELECT id, serverId, status, totalAmount FROM orders WHERE customerId = :id")
    fun getOrderSummaries(id: Long): Flow<List<OrderSummary>>
    
    // Use transactions for batch operations
    @Transaction
    suspend fun insertWithItems(order: OrderEntity, items: List<OrderItemEntity>) {
        orderDao.insert(order)
        orderItemDao.insertAll(items)
    }
}
```

## Testing

```kotlin
@Test
fun `sync resolves conflict with server wins for confirmed orders`() = runTest {
    val local = OrderEntity(serverId = "1", status = "pending", version = 1)
    val remote = OrderEntity(serverId = "1", status = "confirmed", version = 2)
    
    val resolved = ConflictResolver().resolve(local, remote, ConflictStrategy.Merge)
    
    assertEquals("confirmed", resolved.status)
    assertEquals(2, resolved.version)
    assertEquals(SyncStatus.SYNCED, resolved.syncStatus)
}

@Test
fun `offline queue processes in order`() = runTest {
    queue.enqueue("ORDER", "1", "CREATE", order1)
    queue.enqueue("ORDER", "1", "UPDATE", order1Updated)
    queue.enqueue("ORDER", "2", "CREATE", order2)
    
    queue.processQueue()
    
    verify(api).create("ORDER", order1Json)
    verify(api).update("1", order1UpdatedJson)
    verify(api).create("ORDER", order2Json)
}
```