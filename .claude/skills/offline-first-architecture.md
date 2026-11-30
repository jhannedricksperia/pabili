---
name: offline-first-architecture
description: Offline-first Android architecture - Room database, sync engine, conflict resolution, background sync, and network state management
---

# Offline-First Architecture Skill

## Purpose
Complete offline-first architecture for Android POS apps - local database, sync engine, conflict resolution, background synchronization, and seamless online/offline transitions.

## Architecture Overview

```
┌─────────────────────────────────────────────────────────────────┐
│                      OFFLINE-FIRST LAYERS                        │
├─────────────────────────────────────────────────────────────────┤
│  UI Layer (Compose)                                              │
│    └── ViewModels → StateFlow/LiveData                          │
├─────────────────────────────────────────────────────────────────┤
│  Domain Layer (Use Cases)                                        │
│    └── Repository Interfaces                                     │
├─────────────────────────────────────────────────────────────────┤
│  Data Layer                                                      │
│    ├── Local Database (Room)  ← Source of Truth                 │
│    ├── Remote API (Retrofit)                                     │
│    └── Sync Engine                                               │
│         ├── Conflict Resolution                                  │
│         ├── Background Sync (WorkManager)                        │
│         └── Network Monitoring                                   │
└─────────────────────────────────────────────────────────────────┘
```

## Room Database (Local Storage)

### Database Configuration
```kotlin
// data/local/AppDatabase.kt
package com.pabili.pos.data.local

import androidx.room.*
import com.pabili.pos.data.local.dao.*
import com.pabili.pos.data.local.entity.*
import com.pabili.pos.data.local.converters.Converters

@Database(
    entities = [
        ProductEntity::class,
        ProductVariantEntity::class,
        CategoryEntity::class,
        SaleEntity::class,
        SaleItemEntity::class,
        PaymentEntity::class,
        CustomerEntity::class,
        InventoryMovementEntity::class,
        StockReservationEntity::class,
        SyncQueueEntity::class,
        OutboxEventEntity::class,
    ],
    version = 1,
    exportSchema = true
)
@TypeConverters(Converters::class)
abstract class AppDatabase : RoomDatabase() {
    abstract fun productDao(): ProductDao
    abstract fun categoryDao(): CategoryDao
    abstract fun saleDao(): SaleDao
    abstract fun paymentDao(): PaymentDao
    abstract fun customerDao(): CustomerDao
    abstract fun inventoryDao(): InventoryMovementDao
    abstract fun reservationDao(): StockReservationDao
    abstract fun syncQueueDao(): SyncQueueDao
    abstract fun outboxDao(): OutboxDao
    
    companion object {
        @Volatile private var INSTANCE: AppDatabase? = null
        
        fun getInstance(context: Context): AppDatabase {
            return INSTANCE ?: synchronized(this) {
                val instance = Room.databaseBuilder(
                    context.applicationContext,
                    AppDatabase::class.java,
                    "pabili.db"
                )
                    .fallbackToDestructiveMigration()
                    .addCallback(DatabaseCallback())
                    .build()
                INSTANCE = instance
                instance
            }
        }
    }
    
    class DatabaseCallback : RoomDatabase.Callback() {
        override fun onCreate(db: SupportSQLiteDatabase) {
            super.onCreate(db)
            // Insert default data
        }
        
        override fun onOpen(db: SupportSQLiteDatabase) {
            super.onOpen(db)
            // Enable WAL mode for better concurrency
            db.execSQL("PRAGMA journal_mode=WAL;")
            db.execSQL("PRAGMA foreign_keys=ON;")
        }
    }
}
```

### Entities with Sync Metadata
```kotlin
// data/local/entity/SaleEntity.kt
package com.pabili.pos.data.local.entity

import androidx.room.*
import com.pabili.pos.domain.model.SaleStatus
import kotlinx.datetime.Instant

@Entity(
    tableName = "sales",
    indices = [
        Index("serverId", unique = true),
        Index("status"),
        Index("createdAt"),
        Index("customerId"),
    ],
    foreignKeys = [
        ForeignKey(entity = CustomerEntity::class, parentColumns = ["id"], childColumns = ["customerId"], onDelete = ForeignKey.SET_NULL),
    ]
)
data class SaleEntity(
    @PrimaryKey(autoGenerate = true) val id: Long = 0,
    
    // Server sync fields
    @ColumnInfo(name = "server_id") val serverId: Long? = null,
    @ColumnInfo(name = "sync_status") val syncStatus: SyncStatus = SyncStatus.PENDING,
    @ColumnInfo(name = "last_synced_at") val lastSyncedAt: Instant? = null,
    @ColumnInfo(name = "version") val version: Int = 1,
    @ColumnInfo(name = "deleted") val deleted: Boolean = false,
    
    // Business fields
    val invoiceNumber: String,
    val customerId: Long? = null,
    val cashierId: Long,
    val status: SaleStatus = SaleStatus.COMPLETED,
    val subtotal: Long, // cents
    val discount: Long = 0,
    val taxAmount: Long = 0,
    val totalAmount: Long,
    val paidAmount: Long,
    val changeAmount: Long = 0,
    val notes: String? = null,
    val createdAt: Instant = Instant.now(),
    val updatedAt: Instant = Instant.now(),
)

enum class SyncStatus {
    SYNCED, PENDING, CONFLICT, FAILED
}
```

### Sync Queue (Outbox Pattern)
```kotlin
// data/local/entity/SyncQueueEntity.kt
package com.pabili.pos.data.local.entity

import androidx.room.*
import kotlinx.datetime.Instant

@Entity(
    tableName = "sync_queue",
    indices = [
        Index("entity_type", "entity_id"),
        Index("status", "priority", "createdAt"),
    ]
)
data class SyncQueueEntity(
    @PrimaryKey(autoGenerate = true) val id: Long = 0,
    val entityType: String, // "sale", "payment", "customer", "inventory"
    val entityId: Long,
    val operation: SyncOperation, // CREATE, UPDATE, DELETE
    val payload: String, // JSON
    val priority: Int = 0, // Higher = more urgent
    val retryCount: Int = 0,
    val status: SyncQueueStatus = SyncQueueStatus.PENDING,
    val errorMessage: String? = null,
    val createdAt: Instant = Instant.now(),
    val updatedAt: Instant = Instant.now(),
)

enum class SyncOperation { CREATE, UPDATE, DELETE }
enum class SyncQueueStatus { PENDING, PROCESSING, COMPLETED, FAILED, DEAD_LETTER }
```

### DAOs
```kotlin
// data/local/dao/SaleDao.kt
package com.pabili.pos.data.local.dao

import androidx.room.*
import com.pabili.pos.data.local.entity.SaleEntity
import com.pabili.pos.data.local.entity.SaleItemEntity
import kotlinx.coroutines.flow.Flow
import kotlinx.datetime.Instant

@Dao
interface SaleDao {
    @Insert(onConflict = OnConflictStrategy.REPLACE)
    suspend fun insertSale(sale: SaleEntity): Long
    
    @Insert(onConflict = OnConflictStrategy.REPLACE)
    suspend fun insertSaleItems(items: List<SaleItemEntity>)
    
    @Transaction
    suspend fun insertSaleWithItems(sale: SaleEntity, items: List<SaleItemEntity>) {
        val id = insertSale(sale)
        items.forEach { it.saleId = id }
        insertSaleItems(items)
    }
    
    @Query("SELECT * FROM sales WHERE id = :id")
    fun getSaleById(id: Long): Flow<SaleEntity?>
    
    @Query("SELECT * FROM sales WHERE server_id = :serverId")
    fun getSaleByServerId(serverId: Long): Flow<SaleEntity?>
    
    @Query("SELECT * FROM sales WHERE sync_status IN (:statuses) ORDER BY created_at DESC")
    fun getSalesByStatus(statuses: List<SyncStatus>): Flow<List<SaleEntity>>
    
    @Query("SELECT * FROM sales WHERE date(created_at) = date(:date) ORDER BY created_at DESC")
    fun getSalesByDate(date: Instant): Flow<List<SaleEntity>>
    
    @Query("SELECT * FROM sales WHERE sync_status = :status ORDER BY created_at LIMIT :limit")
    fun getPendingSales(status: SyncStatus, limit: Int): Flow<List<SaleEntity>>
    
    @Query("UPDATE sales SET sync_status = :status, last_synced_at = :syncedAt, version = version + 1 WHERE id = :id")
    suspend fun updateSyncStatus(id: Long, status: SyncStatus, syncedAt: Instant)
    
    @Query("UPDATE sales SET deleted = 1, sync_status = :status, updated_at = :updatedAt WHERE id = :id")
    suspend fun softDelete(id: Long, status: SyncStatus, updatedAt: Instant)
    
    @Query("SELECT * FROM sales WHERE sync_status = :status AND version < :serverVersion")
    fun getConflictedSales(status: SyncStatus, serverVersion: Int): Flow<List<SaleEntity>>
}
```

```kotlin
// data/local/dao/SyncQueueDao.kt
package com.pabili.pos.data.local.dao

import androidx.room.*
import com.pabili.pos.data.local.entity.SyncQueueEntity
import kotlinx.coroutines.flow.Flow
import kotlinx.datetime.Instant

@Dao
interface SyncQueueDao {
    @Insert(onConflict = OnConflictStrategy.REPLACE)
    suspend fun enqueue(item: SyncQueueEntity): Long
    
    @Insert(onConflict = OnConflictStrategy.REPLACE)
    suspend fun enqueueAll(items: List<SyncQueueEntity>)
    
    @Query("SELECT * FROM sync_queue WHERE status = :status ORDER BY priority DESC, created_at ASC LIMIT :limit")
    fun getPendingItems(status: SyncQueueStatus, limit: Int): Flow<List<SyncQueueEntity>>
    
    @Query("UPDATE sync_queue SET status = :status, retry_count = retry_count + 1, updated_at = :updatedAt WHERE id = :id")
    suspend fun updateStatus(id: Long, status: SyncQueueStatus, updatedAt: Instant)
    
    @Query("UPDATE sync_queue SET status = :status, error_message = :error, updated_at = :updatedAt WHERE id = :id")
    suspend fun markFailed(id: Long, error: String, updatedAt: Instant)
    
    @Query("DELETE FROM sync_queue WHERE id = :id")
    suspend fun remove(id: Long)
    
    @Query("DELETE FROM sync_queue WHERE status = :status AND created_at < :cutoff")
    suspend fun cleanupOld(status: SyncQueueStatus, cutoff: Instant): Int
}
```

## Sync Engine

### Core Sync Engine
```kotlin
// sync/SyncEngine.kt
package com.pabili.pos.sync

import com.pabili.pos.data.local.AppDatabase
import com.pabili.pos.data.local.dao.SyncQueueDao
import com.pabili.pos.data.local.entity.SyncQueueEntity
import com.pabili.pos.data.local.entity.SyncOperation
import com.pabili.pos.data.local.entity.SyncQueueStatus
import com.pabili.pos.data.remote.ApiService
import com.pabili.pos.data.remote.dto.*
import com.pabili.pos.domain.mapper.EntityMapper
import kotlinx.coroutines.*
import kotlinx.datetime.Instant
import javax.inject.Inject
import javax.inject.Singleton

@Singleton
class SyncEngine @Inject constructor(
    private val db: AppDatabase,
    private val api: ApiService,
    private val mapper: EntityMapper,
    private val networkMonitor: NetworkMonitor,
    private val conflictResolver: ConflictResolver,
) {
    private val scope = CoroutineScope(Dispatchers.IO + SupervisorJob())
    private val SYNC_BATCH_SIZE = 50
    private val MAX_RETRIES = 3
    
    // Start periodic sync
    fun startPeriodicSync() {
        scope.launch {
            while (true) {
                if (networkMonitor.isConnected()) {
                    sync()
                }
                delay(30_000) // 30 seconds
            }
        }
    }
    
    // Manual sync trigger
    suspend fun sync(): SyncResult {
        return try {
            val pendingItems = db.syncQueueDao().getPendingItems(
                SyncQueueStatus.PENDING, SYNC_BATCH_SIZE
            ).first()
            
            if (pendingItems.isEmpty()) {
                return SyncResult(success = true, processed = 0)
            }
            
            var processed = 0
            var failed = 0
            
            for (item in pendingItems) {
                val result = processItem(item)
                if (result) processed++ else failed++
                
                // Check network between items
                if (!networkMonitor.isConnected()) break
            }
            
            SyncResult(success = failed == 0, processed = processed, failed = failed)
        } catch (e: Exception) {
            SyncResult(success = false, error = e.message)
        }
    }
    
    private suspend fun processItem(item: SyncQueueEntity): Boolean {
        db.syncQueueDao().updateStatus(item.id, SyncQueueStatus.PROCESSING, Instant.now())
        
        return try {
            when (item.entityType) {
                "sale" -> syncSale(item)
                "payment" -> syncPayment(item)
                "customer" -> syncCustomer(item)
                "inventory" -> syncInventory(item)
                else -> false
            }
        } catch (e: Exception) {
            handleFailure(item, e)
            false
        }
    }
    
    private suspend fun syncSale(item: SyncQueueEntity): Boolean {
        val operation = item.operation
        val payload = mapper.fromJson<SaleDto>(item.payload)
        
        return when (operation) {
            SyncOperation.CREATE -> {
                val response = api.createSale(payload)
                if (response.isSuccessful) {
                    updateLocalSaleId(item.entityId, response.body()!!.serverId)
                    db.syncQueueDao().remove(item.id)
                    true
                } else false
            }
            SyncOperation.UPDATE -> {
                val response = api.updateSale(item.entityId, payload)
                if (response.isSuccessful) {
                    db.syncQueueDao().remove(item.id)
                    true
                } else if (response.code == 409) { // Conflict
                    handleConflict(item, response.body()!!.serverVersion)
                    false
                } else false
            }
            SyncOperation.DELETE -> {
                val response = api.deleteSale(item.entityId)
                if (response.isSuccessful) {
                    db.syncQueueDao().remove(item.id)
                    true
                } else false
            }
        }
    }
    
    private suspend fun handleConflict(item: SyncQueueEntity, serverVersion: Int) {
        val localEntity = db.saleDao().getSaleById(item.entityId).first()
        val serverEntity = api.getSale(item.entityId).execute().body()
        
        val resolved = conflictResolver.resolve(localEntity!!, serverEntity!!)
        
        if (resolved != null) {
            // Update local with resolved version
            db.saleDao().updateSale(resolved)
            // Re-queue with new payload
            val newPayload = mapper.toJson(resolved)
            db.syncQueueDao().enqueue(item.copy(payload = newPayload, operation = SyncOperation.UPDATE))
        } else {
            // Move to dead letter queue
            db.syncQueueDao().markFailed(item.id, "Conflict resolution failed", Instant.now())
        }
    }
    
    private suspend fun handleFailure(item: SyncQueueEntity, error: Exception) {
        val retryCount = item.retryCount + 1
        if (retryCount >= MAX_RETRIES) {
            db.syncQueueDao().markFailed(item.id, error.message ?: "Max retries exceeded", Instant.now())
        } else {
            db.syncQueueDao().updateStatus(item.id, SyncQueueStatus.PENDING, Instant.now())
        }
    }
    
    private suspend fun updateLocalSaleId(localId: Long, serverId: Long) {
        db.runInTransaction {
            db.saleDao().updateServerId(localId, serverId, SyncStatus.SYNCED, Instant.now())
        }
    }
}

data class SyncResult(
    val success: Boolean,
    val processed: Int = 0,
    val failed: Int = 0,
    val error: String? = null,
)
```

### Conflict Resolution
```kotlin
// sync/ConflictResolver.kt
package com.pabili.pos.sync

import com.pabili.pos.data.local.entity.SaleEntity
import com.pabili.pos.data.remote.dto.SaleDto
import kotlinx.datetime.Instant

interface ConflictResolver {
    fun resolve(local: SaleEntity, server: SaleDto): SaleEntity?
}

class SaleConflictResolver : ConflictResolver {
    override fun resolve(local: SaleEntity, server: SaleDto): SaleEntity? {
        // Strategy: Last-write-wins with manual review for high-value
        if (local.totalAmount > 100000) { // > ₱1000
            return null // Require manual resolution
        }
        
        // Server wins for most cases (POS is usually the source of truth)
        return local.copy(
            serverId = server.id,
            syncStatus = SyncStatus.SYNCED,
            version = server.version,
            lastSyncedAt = Instant.now(),
            // Keep local business data but update sync metadata
            subtotal = server.subtotal,
            discount = server.discount,
            taxAmount = server.taxAmount,
            totalAmount = server.totalAmount,
            paidAmount = server.paidAmount,
            changeAmount = server.changeAmount,
            status = server.status,
            updatedAt = Instant.now(),
        )
    }
}

// Advanced: Field-level merging
class FieldLevelConflictResolver : ConflictResolver {
    override fun resolve(local: SaleEntity, server: SaleDto): SaleEntity? {
        val merged = local.copy(
            serverId = server.id,
            syncStatus = SyncStatus.SYNCED,
            version = server.version,
            lastSyncedAt = Instant.now(),
            updatedAt = Instant.now(),
        )
        
        // Merge non-conflicting fields
        // For sales, typically server is authoritative
        // But preserve local notes if server doesn't have them
        return if (server.notes.isNullOrBlank() && local.notes.isNotBlank()) {
            merged.copy(notes = local.notes)
        } else {
            merged
        }
    }
}
```

## Network Monitoring

```kotlin
// network/NetworkMonitor.kt
package com.pabili.pos.network

import android.content.Context
import android.net.ConnectivityManager
import android.net.Network
import android.net.NetworkCapabilities
import android.net.NetworkRequest
import androidx.lifecycle.Lifecycle
import androidx.lifecycle.LifecycleObserver
import androidx.lifecycle.OnLifecycleEvent
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import javax.inject.Inject
import javax.inject.Singleton

@Singleton
class NetworkMonitor @Inject constructor(
    private val context: Context,
) : LifecycleObserver {
    private val connectivityManager = context.getSystemService(Context.CONNECTIVITY_SERVICE) as ConnectivityManager
    private val networkCallback = object : ConnectivityManager.NetworkCallback() {
        override fun onCapabilitiesChanged(network: Network, capabilities: NetworkCapabilities) {
            _isConnected.value = capabilities.hasCapability(NetworkCapabilities.NET_CAPABILITY_INTERNET) &&
                                 capabilities.hasCapability(NetworkCapabilities.NET_CAPABILITY_VALIDATED)
        }
        
        override fun onLost(network: Network) {
            _isConnected.value = false
        }
    }
    
    private val _isConnected = MutableStateFlow(false)
    val isConnected: StateFlow<Boolean> = _isConnected
    
    private val _connectionType = MutableStateFlow<ConnectionType>(ConnectionType.NONE)
    val connectionType: StateFlow<ConnectionType> = _connectionType
    
    @OnLifecycleEvent(Lifecycle.Event.ON_START)
    fun start() {
        val request = NetworkRequest.Builder()
            .addCapability(NetworkCapabilities.NET_CAPABILITY_INTERNET)
            .build()
        connectivityManager.registerNetworkCallback(request, networkCallback)
        updateCurrentNetwork()
    }
    
    @OnLifecycleEvent(Lifecycle.Event.ON_STOP)
    fun stop() {
        connectivityManager.unregisterNetworkCallback(networkCallback)
    }
    
    private fun updateCurrentNetwork() {
        val network = connectivityManager.activeNetwork
        val capabilities = network?.let { connectivityManager.getNetworkCapabilities(it) }
        _isConnected.value = capabilities?.hasCapability(NetworkCapabilities.NET_CAPABILITY_INTERNET) == true &&
                             capabilities?.hasCapability(NetworkCapabilities.NET_CAPABILITY_VALIDATED) == true
        
        _connectionType.value = when {
            capabilities?.hasTransport(NetworkCapabilities.TRANSPORT_WIFI) == true -> ConnectionType.WIFI
            capabilities?.hasTransport(NetworkCapabilities.TRANSPORT_CELLULAR) == true -> ConnectionType.CELLULAR
            capabilities?.hasTransport(NetworkCapabilities.TRANSPORT_ETHERNET) == true -> ConnectionType.ETHERNET
            else -> ConnectionType.NONE
        }
    }
}

enum class ConnectionType { NONE, WIFI, CELLULAR, ETHERNET }
```

## Repository with Offline-First

```kotlin
// data/repository/SaleRepositoryImpl.kt
package com.pabili.pos.data.repository

import com.pabili.pos.data.local.AppDatabase
import com.pabili.pos.data.local.dao.SaleDao
import com.pabili.pos.data.local.dao.SyncQueueDao
import com.pabili.pos.data.local.entity.SaleEntity
import com.pabili.pos.data.local.entity.SyncQueueEntity
import com.pabili.pos.data.local.entity.SyncOperation
import com.pabili.pos.data.remote.ApiService
import com.pabili.pos.domain.model.Sale
import com.pabili.pos.domain.repository.SaleRepository
import kotlinx.coroutines.flow.*
import kotlinx.datetime.Instant
import javax.inject.Inject
import javax.inject.Singleton

@Singleton
class SaleRepositoryImpl @Inject constructor(
    private val db: AppDatabase,
    private val saleDao: SaleDao,
    private val syncQueueDao: SyncQueueDao,
    private val api: ApiService,
    private val mapper: SaleMapper,
) : SaleRepository {
    
    override suspend fun createSale(sale: Sale): Result<Sale> = db.runInTransaction {
        // 1. Save locally first (source of truth)
        val entity = mapper.toEntity(sale)
        val localId = saleDao.insertSale(entity)
        entity.id = localId
        
        // 2. Queue for sync
        val syncItem = SyncQueueEntity(
            entityType = "sale",
            entityId = localId,
            operation = SyncOperation.CREATE,
            payload = mapper.toJson(entity),
            priority = 10, // High priority for sales
        )
        syncQueueDao.enqueue(syncItem)
        
        Result.success(mapper.toDomain(entity))
    }
    
    override suspend fun updateSale(sale: Sale): Result<Sale> = db.runInTransaction {
        val entity = mapper.toEntity(sale)
        saleDao.updateSale(entity)
        
        val syncItem = SyncQueueEntity(
            entityType = "sale",
            entityId = entity.id,
            operation = SyncOperation.UPDATE,
            payload = mapper.toJson(entity),
            priority = 5,
        )
        syncQueueDao.enqueue(syncItem)
        
        Result.success(mapper.toDomain(entity))
    }
    
    override fun observeSales(): Flow<Result<List<Sale>>> {
        return saleDao.getSalesByStatus(listOf(SyncStatus.SYNCED, SyncStatus.PENDING))
            .map { entities ->
                Result.success(entities.map(mapper::toDomain))
            }
            .catch { emit(Result.failure(it)) }
    }
    
    override fun observePendingSyncCount(): Flow<Int> {
        return syncQueueDao.getPendingCount(SyncQueueStatus.PENDING)
            .map { it ?: 0 }
    }
    
    override suspend fun getSaleById(id: Long): Result<Sale> = try {
        val entity = saleDao.getSaleById(id).first()
        entity?.let { Result.success(mapper.toDomain(it)) } 
            ?: Result.failure(NotFoundException("Sale $id"))
    } catch (e: Exception) {
        Result.failure(e)
    }
}
```

## WorkManager Background Sync

```kotlin
// sync/SyncWorker.kt
package com.pabili.pos.sync

import android.content.Context
import androidx.work.CoroutineWorker
import androidx.work.WorkerParameters
import kotlinx.coroutines.CoroutineScope

class SyncWorker(
    context: Context,
    params: WorkerParameters,
    private val syncEngine: SyncEngine,
) : CoroutineWorker(context, params) {
    
    override suspend fun doWork(): Result {
        return try {
            val networkType = inputData.getString("network_type", "any")
            val onlyWifi = networkType == "wifi"
            
            // Check constraints
            if (onlyWifi && !isWifiConnected()) {
                return Result.retry()
            }
            
            val result = syncEngine.sync()
            
            if (result.success) {
                Result.success()
            } else if (result.failed > 0) {
                Result.retry()
            } else {
                Result.success()
            }
        } catch (e: Exception) {
            Result.retry()
        }
    }
    
    private fun isWifiConnected(): Boolean {
        // Check connectivity
        return true
    }
}

// Scheduling
class SyncScheduler @Inject constructor(
    private val workManager: androidx.work.WorkManager,
) {
    fun schedulePeriodicSync() {
        val request = androidx.work.PeriodicWorkRequestBuilder<SyncWorker>(15, TimeUnit.MINUTES)
            .setConstraints(
                androidx.work.Constraints.Builder()
                    .setRequiredNetworkType(androidx.work.NetworkType.CONNECTED)
                    .setRequiresBatteryNotLow(true)
                    .build()
            )
            .addTag("periodic_sync")
            .build()
        
        workManager.enqueueUniquePeriodicWork(
            "periodic_sync",
            androidx.work.ExistingPeriodicWorkPolicy.KEEP,
            request
        )
    }
    
    fun scheduleImmediateSync(onlyWifi: Boolean = false) {
        val data = androidx.work.Data.Builder()
            .putString("network_type", if (onlyWifi) "wifi" else "any")
            .build()
        
        val request = androidx.work.OneTimeWorkRequestBuilder<SyncWorker>()
            .setInputData(data)
            .addTag("immediate_sync")
            .build()
        
        workManager.enqueue(request)
    }
}
```

## UI State Management

```kotlin
// presentation/sales/SalesViewModel.kt
package com.pabili.pos.presentation.sales

import androidx.lifecycle.ViewModel
import androidx.lifecycle.viewModelScope
import com.pabili.pos.domain.model.Sale
import com.pabili.pos.domain.repository.SaleRepository
import com.pabili.pos.sync.SyncEngine
import dagger.hilt.android.lifecycle.HiltViewModel
import kotlinx.coroutines.flow.*
import kotlinx.coroutines.launch
import javax.inject.Inject

@HiltViewModel
class SalesViewModel @Inject constructor(
    private val repository: SaleRepository,
    private val syncEngine: SyncEngine,
    private val networkMonitor: NetworkMonitor,
) : ViewModel() {
    
    val isOnline = networkMonitor.isConnected
        .stateIn(viewModelScope, SharingStarted.WhileSubscribed(), false)
    
    val syncStatus = networkMonitor.connectionType
        .map { it != ConnectionType.NONE }
        .stateIn(viewModelScope, SharingStarted.WhileSubscribed(), false)
    
    val sales: StateFlow<Result<List<Sale>>> = repository.observeSales()
        .stateIn(viewModelScope, SharingStarted.WhileSubscribed(), Result.success(emptyList()))
    
    val pendingSyncCount: StateFlow<Int> = repository.observePendingSyncCount()
        .stateIn(viewModelScope, SharingStarted.WhileSubscribed(), 0)
    
    fun createSale(sale: Sale) {
        viewModelScope.launch {
            repository.createSale(sale)
            // Immediately trigger sync
            syncEngine.sync()
        }
    }
    
    fun triggerSync() {
        viewModelScope.launch {
            syncEngine.sync()
        }
    }
}
```

## Testing

```kotlin
// sync/SyncEngineTest.kt
class SyncEngineTest {
    @Test
    fun `sync processes pending items`() = runTest {
        val db = createTestDatabase()
        val api = mockApi()
        val engine = SyncEngine(db, api, mapper, networkMonitor, conflictResolver)
        
        // Add items to sync queue
        db.syncQueueDao().enqueueAll(testItems())
        
        // Mock network as connected
        whenever(networkMonitor.isConnected()).thenReturn(true)
        
        val result = engine.sync()
        
        assertTrue(result.success)
        assertEquals(testItems().size, result.processed)
    }
    
    @Test
    fun `conflict resolution works`() = runTest {
        val local = createLocalSale()
        val server = createServerSale()
        
        val resolved = conflictResolver.resolve(local, server)
        
        assertNotNull(resolved)
        assertEquals(server.id, resolved!!.serverId)
        assertEquals(SyncStatus.SYNCED, resolved.syncStatus)
    }
}
```