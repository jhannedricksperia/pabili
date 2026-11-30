---
name: kotlin-android
description: Kotlin Android development patterns - coroutines, flows, Jetpack Compose, Room, Hilt, and modern Android architecture
---

# Kotlin Android Development Skill

## Purpose
Modern Android development patterns using Kotlin, coroutines, Jetpack Compose, Room, Hilt DI, and clean architecture.

## Project Setup

### build.gradle.kts (Project)
```kotlin
// build.gradle.kts
plugins {
    id("com.android.application") version "8.3.0" apply false
    id("org.jetbrains.kotlin.android") version "1.9.20" apply false
    id("com.google.dagger.hilt.android") version "2.48" apply false
    id("com.google.gms.google-services") version "4.4.0" apply false
}
```

### build.gradle.kts (App Module)
```kotlin
// app/build.gradle.kts
plugins {
    id("com.android.application")
    id("org.jetbrains.kotlin.android")
    id("com.google.dagger.hilt.android")
    id("kotlin-kapt")
    id("kotlin-parcelize")
}

android {
    namespace = "com.pabili.pos"
    compileSdk = 34

    defaultConfig {
        applicationId = "com.pabili.pos"
        minSdk = 24
        targetSdk = 34
        versionCode = 1
        versionName = "1.0"
        testInstrumentationRunner = "androidx.test.runner.AndroidJUnitRunner"
        vectorDrawables.useSupportLibrary = true
    }

    buildFeatures {
        compose = true
        viewBinding = true
        dataBinding = true
    }

    composeOptions {
        kotlinCompilerExtensionVersion = "1.5.11"
    }

    kotlinOptions {
        jvmTarget = "17"
    }

    packagingOptions {
        resources {
            excludes += "/META-INF/{AL2.0,LGPL2.1,LICENSE,NOTICE}"
        }
    }
}

dependencies {
    // Core
    implementation("androidx.core:core-ktx:1.12.0")
    implementation("androidx.lifecycle:lifecycle-runtime-ktx:2.7.0")
    implementation("androidx.activity:activity-compose:1.8.2")

    // Compose BOM
    implementation(platform("androidx.compose:compose-bom:2024.02.00"))
    implementation("androidx.compose.ui:ui")
    implementation("androidx.compose.ui:ui-graphics")
    implementation("androidx.compose.ui:ui-tooling-preview")
    implementation("androidx.compose.material3:material3")
    implementation("androidx.compose.material:material-icons-extended")
    implementation("androidx.constraintlayout:constraintlayout-compose:1.0.1")

    // Navigation
    implementation("androidx.navigation:navigation-compose:2.7.6")

    // Hilt
    implementation("com.google.dagger:hilt-android:2.48")
    kapt("com.google.dagger:hilt-compiler:2.48")

    // Room
    implementation("androidx.room:room-runtime:2.6.1")
    implementation("androidx.room:room-ktx:2.6.1")
    kapt("androidx.room:room-compiler:2.6.1")

    // Coroutines & Flow
    implementation("org.jetbrains.kotlinx:kotlinx-coroutines-android:1.7.3")
    implementation("org.jetbrains.kotlinx:kotlinx-coroutines-play-services:1.7.3")

    // Retrofit & OkHttp
    implementation("com.squareup.retrofit2:retrofit:2.9.0")
    implementation("com.squareup.retrofit2:converter-moshi:2.9.0")
    implementation("com.squareup.okhttp3:okhttp:4.12.0")
    implementation("com.squareup.okhttp3:logging-interceptor:4.12.0")

    // Moshi
    implementation("com.squareup.moshi:moshi-kotlin:1.15.1")
    kapt("com.squareup.moshi:moshi-kotlin-codegen:1.15.1")

    // Coil (Image loading)
    implementation("io.coil-kt:coil-compose:2.5.0")

    // WorkManager
    implementation("androidx.work:work-runtime-ktx:2.9.0")

    // Testing
    testImplementation("junit:junit:4.13.2")
    testImplementation("org.mockito:mockito-core:5.7.0")
    testImplementation("org.mockito.kotlin:mockito-kotlin:5.1.0")
    testImplementation("kotlinx-coroutines-test:1.7.3")
    androidTestImplementation("androidx.test.ext:junit:1.1.5")
    androidTestImplementation("androidx.test.espresso:espresso-core:3.5.1")
    androidTestImplementation("androidx.compose.ui:ui-test-junit4:1.6.0")
    androidTestImplementation("com.google.dagger:hilt-android-testing:2.48")
    kaptAndroidTest("com.google.dagger:hilt-compiler:2.48")
}

kapt {
    correctErrorTypes = true
    javacOptions {
        option("-Xlint:unchecked")
    }
}
```

## Architecture

### Domain Layer
```kotlin
// domain/model/Product.kt
package com.pabili.pos.domain.model

import kotlinx.serialization.Serializable

@Serializable
data class Product(
    val id: Long,
    val sku: String,
    val name: String,
    val description: String,
    val price: Money,
    val taxRate: TaxRate,
    val category: Category,
    val variants: List<ProductVariant>,
    val isActive: Boolean = true,
    val createdAt: Instant,
    val updatedAt: Instant,
)

@Serializable
data class Money(
    val amount: Long, // In minor units (cents)
    val currency: String = "PHP"
) {
    companion object {
        fun fromDouble(value: Double, currency: String = "PHP"): Money =
            Money((value * 100).roundToLong(), currency)
    }
    
    operator fun plus(other: Money): Money = Money(amount + other.amount, currency)
    operator fun minus(other: Money): Money = Money(amount - other.amount, currency)
    operator fun times(factor: Double): Money = Money((amount * factor).roundToLong(), currency)
    
    fun toDouble(): Double = amount / 100.0
    override fun toString(): String = "₱${"%,.2f".format(amount / 100.0)}"
}

@Serializable
enum class TaxRate {
    VAT_12(0.12),
    VAT_EXEMPT(0.0),
    ZERO_RATED(0.0);
    
    val rate: Double
}

@Serializable
data class Category(
    val id: Long,
    val name: String,
    val parentId: Long?
)

@Serializable
data class ProductVariant(
    val id: Long,
    val productId: Long,
    val sku: String,
    val name: String,
    val barcode: String?,
    val price: Money,
    val cost: Money,
    val stockQuantity: Int,
    val reservedQuantity: Int,
    val reorderPoint: Int,
)
```

### Repository Pattern
```kotlin
// domain/repository/ProductRepository.kt
package com.pabili.pos.domain.repository

import com.pabili.pos.domain.model.Product
import kotlinx.coroutines.flow.Flow

interface ProductRepository {
    suspend fun getProduct(id: Long): Result<Product>
    suspend fun getProducts(categoryId: Long? = null, query: String? = null): Result<List<Product>>
    suspend fun searchProducts(query: String): Result<List<Product>>
    suspend fun getProductByBarcode(barcode: String): Result<Product?>
    
    // Offline-first: returns cached data immediately, updates from network
    fun observeProducts(categoryId: Long? = null): Flow<Result<List<Product>>>
}
```

### Data Layer - Room Database
```kotlin
// data/local/dao/ProductDao.kt
package com.pabili.pos.data.local.dao

import androidx.room.*
import com.pabili.pos.domain.model.Product
import com.pabili.pos.domain.model.ProductVariant
import kotlinx.coroutines.flow.Flow

@Dao
interface ProductDao {
    @Insert(onConflict = OnConflictStrategy.REPLACE)
    suspend fun insertProducts(products: List<ProductEntity>)

    @Insert(onConflict = OnConflictStrategy.REPLACE)
    suspend fun insertVariants(variants: List<ProductVariantEntity>)

    @Query("SELECT * FROM products WHERE id = :id")
    fun getProductById(id: Long): Flow<ProductEntity?>

    @Query("SELECT * FROM products WHERE category_id = :categoryId ORDER BY name")
    fun getProductsByCategory(categoryId: Long): Flow<List<ProductEntity>>

    @Query("SELECT * FROM products WHERE sku LIKE :query OR name LIKE :query ORDER BY name LIMIT 50")
    fun searchProducts(query: String): Flow<List<ProductEntity>>

    @Query("SELECT * FROM products WHERE is_active = 1 ORDER BY name")
    fun getAllActiveProducts(): Flow<List<ProductEntity>>

    @Query("DELETE FROM products")
    suspend fun clearAllProducts()

    @RawQuery(observedEntities = [ProductEntity::class])
    fun getProductByBarcode(barcode: String): Flow<ProductEntity?>
}

@Entity(tableName = "products")
data class ProductEntity(
    @PrimaryKey val id: Long,
    val sku: String,
    val name: String,
    val description: String,
    val priceAmount: Long,
    val priceCurrency: String,
    val taxRate: String,
    val categoryId: Long,
    val isActive: Boolean,
    val createdAt: Long,
    val updatedAt: Long,
)

@Entity(
    tableName = "product_variants",
    foreignKeys = [ForeignKey(entity = ProductEntity::class, parentColumns = ["id"], childColumns = ["productId"], onDelete = ForeignKey.CASCADE)],
    indices = [Index("productId"), Index("barcode", unique = true)]
)
data class ProductVariantEntity(
    @PrimaryKey val id: Long,
    val productId: Long,
    val sku: String,
    val name: String,
    val barcode: String?,
    val priceAmount: Long,
    val priceCurrency: String,
    val costAmount: Long,
    val costCurrency: String,
    val stockQuantity: Int,
    val reservedQuantity: Int,
    val reorderPoint: Int,
)
```

### Data Layer - Repository Implementation
```kotlin
// data/repository/ProductRepositoryImpl.kt
package com.pabili.pos.data.repository

import com.pabili.pos.data.local.dao.ProductDao
import com.pabili.pos.data.remote.ApiService
import com.pabili.pos.data.remote.dto.ProductDto
import com.pabili.pos.domain.model.Product
import com.pabili.pos.domain.repository.ProductRepository
import kotlinx.coroutines.flow.*
import javax.inject.Inject

class ProductRepositoryImpl @Inject constructor(
    private val dao: ProductDao,
    private val api: ApiService,
    private val mapper: ProductMapper,
) : ProductRepository {

    override suspend fun getProduct(id: Long): Result<Product> = try {
        val entity = dao.getProductById(id).first()
        entity?.let { Result.success(mapper.toDomain(it)) } 
            ?: Result.failure(NotFoundException("Product $id"))
    } catch (e: Exception) {
        Result.failure(e)
    }

    override suspend fun getProducts(categoryId: Long? = null, query: String? = null): Result<List<Product>> = try {
        val entities = when {
            categoryId != null -> dao.getProductsByCategory(categoryId).first()
            query != null -> dao.searchProducts("%$query%").first()
            else -> dao.getAllActiveProducts().first()
        }
        Result.success(entities.map(mapper::toDomain))
    } catch (e: Exception) {
        Result.failure(e)
    }

    override suspend fun searchProducts(query: String): Result<List<Product>> = 
        getProducts(query = query)

    override suspend fun getProductByBarcode(barcode: String): Result<Product?> = try {
        val entity = dao.getProductByBarcode(barcode).first()
        Result.success(entity?.let(mapper::toDomain))
    } catch (e: Exception) {
        Result.failure(e)
    }

    override fun observeProducts(categoryId: Long? = null): Flow<Result<List<Product>>> {
        val sourceFlow = when {
            categoryId != null -> dao.getProductsByCategory(categoryId)
            else -> dao.getAllActiveProducts()
        }
        
        return sourceFlow
            .map { Result.success(it.map(mapper::toDomain)) }
            .catch { emit(Result.failure(it)) }
            .onStart { emit(Result.success(emptyList())) } // Immediate cached data
    }
}
```

### Network Layer
```kotlin
// data/remote/ApiService.kt
package com.pabili.pos.data.remote

import com.pabili.pos.data.remote.dto.ApiResponse
import com.pabili.pos.data.remote.dto.ProductDto
import retrofit2.http.*
import kotlinx.coroutines.flow.Flow

interface ApiService {
    @GET("products")
    suspend fun getProducts(
        @Query("category_id") categoryId: Long? = null,
        @Query("search") search: String? = null,
        @Query("page") page: Int = 1,
        @Query("per_page") perPage: Int = 50,
    ): ApiResponse<List<ProductDto>>

    @GET("products/{id}")
    suspend fun getProduct(@Path("id") id: Long): ApiResponse<ProductDto>

    @GET("products/barcode/{barcode}")
    suspend fun getProductByBarcode(@Path("barcode") barcode: String): ApiResponse<ProductDto?>

    @POST("products/sync")
    suspend fun syncProducts(@Body request: SyncRequest): ApiResponse<SyncResponse>
}

data class SyncRequest(
    val lastSyncTimestamp: Long,
    val deviceId: String,
)

data class SyncResponse(
    val products: List<ProductDto>,
    val deletedProductIds: List<Long>,
    val serverTimestamp: Long,
)
```

### Dependency Injection (Hilt)
```kotlin
// di/DatabaseModule.kt
package com.pabili.pos.di

import android.content.Context
import androidx.room.Room
import com.pabili.pos.data.local.AppDatabase
import com.pabili.pos.data.local.dao.ProductDao
import dagger.Module
import dagger.Provides
import dagger.hilt.InstallIn
import dagger.hilt.components.SingletonComponent
import javax.inject.Singleton

@Module
@InstallIn(SingletonComponent::class)
object DatabaseModule {
    @Provides
    @Singleton
    fun provideDatabase(@ApplicationContext context: Context): AppDatabase =
        Room.databaseBuilder(context, AppDatabase::class.java, "pabili.db")
            .fallbackToDestructiveMigration()
            .build()

    @Provides
    fun provideProductDao(db: AppDatabase): ProductDao = db.productDao()
}
```

```kotlin
// di/NetworkModule.kt
package com.pabili.pos.di

import com.pabili.pos.data.remote.ApiService
import dagger.Module
import dagger.Provides
import dagger.hilt.InstallIn
import dagger.hilt.components.SingletonComponent
import okhttp3.OkHttpClient
import okhttp3.logging.HttpLoggingInterceptor
import retrofit2.Retrofit
import retrofit2.converter.moshi.MoshiConverterFactory
import javax.inject.Singleton

@Module
@InstallIn(SingletonComponent::class)
object NetworkModule {
    @Provides
    @Singleton
    fun provideOkHttpClient(): OkHttpClient = OkHttpClient.Builder()
        .addInterceptor(HttpLoggingInterceptor().setLevel(HttpLoggingInterceptor.Level.BODY))
        .build()

    @Provides
    @Singleton
    fun provideRetrofit(client: OkHttpClient): Retrofit = Retrofit.Builder()
        .baseUrl("https://api.pabili.com/v1/")
        .client(client)
        .addConverterFactory(MoshiConverterFactory.create())
        .build()

    @Provides
    @Singleton
    fun provideApiService(retrofit: Retrofit): ApiService = retrofit.create(ApiService::class.java)
}
```

```kotlin
// di/RepositoryModule.kt
package com.pabili.pos.di

import com.pabili.pos.data.repository.ProductRepositoryImpl
import com.pabili.pos.domain.repository.ProductRepository
import dagger.Module
import dagger.Provides
import dagger.hilt.InstallIn
import dagger.hilt.components.SingletonComponent
import javax.inject.Singleton

@Module
@InstallIn(SingletonComponent::class)
abstract class RepositoryModule {
    @Binds
    @Singleton
    abstract fun bindProductRepository(impl: ProductRepositoryImpl): ProductRepository
}
```

### Use Cases (Domain Layer)
```kotlin
// domain/usecase/GetProductsUseCase.kt
package com.pabili.pos.domain.usecase

import com.pabili.pos.domain.model.Product
import com.pabili.pos.domain.repository.ProductRepository
import kotlinx.coroutines.flow.Flow
import javax.inject.Inject

class GetProductsUseCase @Inject constructor(
    private val repository: ProductRepository,
) {
    operator fun invoke(categoryId: Long? = null): Flow<Result<List<Product>>> =
        repository.observeProducts(categoryId)

    suspend fun execute(categoryId: Long? = null): Result<List<Product>> =
        repository.getProducts(categoryId)
}
```

```kotlin
// domain/usecase/SyncProductsUseCase.kt
package com.pabili.pos.domain.usecase

import com.pabili.pos.data.remote.ApiService
import com.pabili.pos.data.local.dao.ProductDao
import com.pabili.pos.domain.model.Product
import com.pabili.pos.data.remote.dto.ProductDto
import com.pabili.pos.data.mapper.ProductMapper
import javax.inject.Inject

class SyncProductsUseCase @Inject constructor(
    private val api: ApiService,
    private val dao: ProductDao,
    private val mapper: ProductMapper,
    private val preferences: SyncPreferences,
) {
    suspend operator fun invoke(): Result<SyncResult> = try {
        val lastSync = preferences.lastSyncTimestamp
        val deviceId = preferences.deviceId
        
        val response = api.syncProducts(SyncRequest(lastSync, deviceId))
        
        // Apply changes in transaction
        dao.runInTransaction {
            if (response.deletedProductIds.isNotEmpty()) {
                // Handle deletions
            }
            response.products.forEach { dto ->
                dao.insertProducts(listOf(mapper.toEntity(dto)))
                dto.variants?.forEach { variantDto ->
                    dao.insertVariants(listOf(mapper.toVariantEntity(variantDto)))
                }
            }
        }
        
        preferences.lastSyncTimestamp = response.serverTimestamp
        
        Result.success(SyncResult(
            syncedCount = response.products.size,
            deletedCount = response.deletedProductIds.size,
        ))
    } catch (e: Exception) {
        Result.failure(e)
    }
}

data class SyncResult(val syncedCount: Int, val deletedCount: Int)
```

### ViewModel (Presentation)
```kotlin
// presentation/products/ProductsViewModel.kt
package com.pabili.pos.presentation.products

import androidx.lifecycle.ViewModel
import androidx.lifecycle.viewModelScope
import com.pabili.pos.domain.model.Product
import com.pabili.pos.domain.usecase.GetProductsUseCase
import com.pabili.pos.domain.usecase.SyncProductsUseCase
import dagger.hilt.android.lifecycle.HiltViewModel
import kotlinx.coroutines.flow.*
import javax.inject.Inject

@HiltViewModel
class ProductsViewModel @Inject constructor(
    private val getProductsUseCase: GetProductsUseCase,
    private val syncProductsUseCase: SyncProductsUseCase,
) : ViewModel() {

    private val _categoryId = MutableStateFlow<Long?>(null)
    val categoryId: StateFlow<Long?> = _categoryId

    val products: StateFlow<Result<List<Product>>> = _categoryId
        .flatMapLatest { categoryId ->
            getProductsUseCase(categoryId)
                .stateIn(viewModelScope, SharingStarted.WhileSubscribed(), Result.success(emptyList()))
        }

    fun setCategory(categoryId: Long?) {
        _categoryId.value = categoryId
    }

    fun sync() {
        viewModelScope.launch {
            val result = syncProductsUseCase()
            // Handle result
        }
    }
}
```

### Compose UI
```kotlin
// presentation/products/ProductsScreen.kt
package com.pabili.pos.presentation.products

import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.hilt.navigation.compose.hiltViewModel
import com.pabili.pos.domain.model.Product
import com.pabili.pos.ui.theme.PabiliTheme
import kotlinx.coroutines.flow.collectAsStateWithLifecycle

@Composable
fun ProductsScreen(
    viewModel: ProductsViewModel = hiltViewModel(),
    onProductClick: (Product) -> Unit,
) {
    val products by viewModel.products.collectAsStateWithLifecycle()

    Surface(
        modifier = Modifier.fillMaxSize(),
        color = MaterialTheme.colorScheme.background,
    ) {
        Column {
            TopAppBar(
                title = { Text("Products", fontSize = 20.sp) },
                colors = TopAppBarDefaults.topAppBarColors(
                    containerColor = MaterialTheme.colorScheme.primaryContainer,
                ),
            )

            when (products) {
                is Result.Loading -> {
                    Box(modifier = Modifier.fillMaxSize(), contentAlignment = Alignment.Center) {
                        CircularProgressIndicator()
                    }
                }
                is Result.Success -> {
                    if (products.data.isEmpty()) {
                        Box(modifier = Modifier.fillMaxSize(), contentAlignment = Alignment.Center) {
                            Text("No products found", style = MaterialTheme.typography.bodyLarge)
                        }
                    } else {
                        LazyColumn(
                            modifier = Modifier.fillMaxSize(),
                            contentPadding = androidx.compose.foundation.layout.PaddingValues(16.dp),
                            verticalArrangement = androidx.compose.foundation.layout.Arrangement.spacedBy(8.dp),
                        ) {
                            items(products.data) { product ->
                                ProductItem(product = product, onClick = { onProductClick(product) })
                            }
                        }
                    }
                }
                is Result.Error -> {
                    Box(modifier = Modifier.fillMaxSize(), contentAlignment = Alignment.Center) {
                        Column(
                            horizontalAlignment = Alignment.CenterHorizontally,
                            verticalArrangement = Arrangement.spacedBy(16.dp),
                        ) {
                            Text("Error: ${products.exception.message}", style = MaterialTheme.typography.bodyLarge)
                            Button(onClick = { viewModel.sync() }) {
                                Text("Retry")
                            }
                        }
                    }
                }
            }
        }
    }
}

@Composable
fun ProductItem(
    product: Product,
    onClick: () -> Unit,
) {
    Card(
        modifier = Modifier.fillMaxWidth(),
        onClick = onClick,
        colors = CardDefaults.cardColors(
            containerColor = MaterialTheme.colorScheme.surface,
        ),
    ) {
        Row(
            modifier = Modifier.padding(16.dp),
            horizontalArrangement = Arrangement.SpaceBetween,
            verticalAlignment = Alignment.CenterVertically,
        ) {
            Column {
                Text(product.name, style = MaterialTheme.typography.titleMedium)
                Text(product.sku, style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
                Text(product.price.toString(), style = MaterialTheme.typography.titleLarge, color = MaterialTheme.colorScheme.primary)
            }
            
            if (product.variants.isNotEmpty()) {
                Text("${product.variants.sumOf { it.stockQuantity }} in stock", 
                    style = MaterialTheme.typography.bodySmall, 
                    color = MaterialTheme.colorScheme.onSurfaceVariant)
            }
        }
    }
}
```

## Coroutines & Flow Patterns

### Structured Concurrency
```kotlin
// Parallel execution with error handling
suspend fun loadDashboardData(): DashboardData = coroutineScope {
    val productsDeferred = async { getProductsUseCase() }
    val ordersDeferred = async { getRecentOrdersUseCase() }
    val statsDeferred = async { getStatsUseCase() }
    
    DashboardData(
        products = productsDeferred.await().getOrNull() ?: emptyList(),
        recentOrders = ordersDeferred.await().getOrNull() ?: emptyList(),
        stats = statsDeferred.await().getOrNull() ?: DashboardStats.empty(),
    )
}

// Timeout with fallback
suspend fun searchProductsWithTimeout(query: String): Result<List<Product>> = withTimeoutOrNull(5000) {
    searchProductsUseCase(query)
} ?: Result.failure(TimeoutException("Search timed out"))
```

### Flow Operators
```kotlin
// Combine multiple flows
val combinedFlow = combine(
    productsRepository.observeProducts(),
    cartRepository.observeCart(),
) { products, cart ->
    ProductWithCartStatus(products, cart.items)
}

// Debounce search
val searchResults = searchQuery
    .debounce(300)
    .distinctUntilChanged()
    .flatMapLatest { query ->
        if (query.isBlank()) flowOf(emptyList()) 
        else productRepository.searchProducts(query)
    }
    .stateIn(viewModelScope, SharingStarted.WhileSubscribed(), emptyList())

// Retry with exponential backoff
fun <T> Flow<T>.retryWithBackoff(
    maxRetries: Int = 3,
    baseDelayMs: Long = 1000,
): Flow<T> = retryWhen { cause, attempt ->
    if (attempt > maxRetries) throw cause
    delay(baseDelayMs * (2.0.pow(attempt - 1)).toLong())
    true
}
```

## Testing

### ViewModel Test
```kotlin
// presentation/products/ProductsViewModelTest.kt
package com.pabili.pos.presentation.products

import androidx.arch.core.executor.testing.InstantTaskExecutorRule
import com.nhaarman.mockitokotlin2.mock
import com.nhaarman.mockitokotlin2.whenever
import kotlinx.coroutines.flow.flowOf
import kotlinx.coroutines.test.runBlockingTest
import org.junit.Rule
import org.junit.Test

class ProductsViewModelTest {
    @get:Rule
    val instantExecutorRule = InstantTaskExecutorRule()

    private val getProductsUseCase = mock<GetProductsUseCase>()
    private val syncProductsUseCase = mock<SyncProductsUseCase>()
    private val viewModel = ProductsViewModel(getProductsUseCase, syncProductsUseCase)

    @Test
    fun `emits products when use case succeeds`() = runBlockingTest {
        val products = listOf(Product(id = 1, name = "Test", ...))
        whenever(getProductsUseCase(null)).thenReturn(flowOf(Result.Success(products)))

        val result = viewModel.products.first()
        
        assert(result is Result.Success)
        assert(result.data == products)
    }
}
```

### Repository Test (Room)
```kotlin
// data/repository/ProductRepositoryImplTest.kt
package com.pabili.pos.data.repository

import androidx.room.Room
import androidx.test.core.app.ApplicationProvider
import com.pabili.pos.data.local.AppDatabase
import kotlinx.coroutines.test.runBlockingTest
import org.junit.After
import org.junit.Before
import org.junit.Test

class ProductRepositoryImplTest {
    private lateinit var db: AppDatabase
    private lateinit var repository: ProductRepositoryImpl

    @Before
    fun setup() {
        val context = ApplicationProvider.getApplicationContext()
        db = Room.inMemoryDatabaseBuilder(context, AppDatabase::class.java).build()
        repository = ProductRepositoryImpl(db.productDao(), mock(), ProductMapper())
    }

    @After
    fun teardown() = db.close()

    @Test
    fun `insert and retrieve product`() = runBlockingTest {
        val product = Product(id = 1, name = "Test", ...)
        db.productDao().insertProducts(listOf(ProductMapper.toEntity(product)))
        
        val result = repository.getProduct(1)
        
        assert(result is Result.Success)
        assert(result.data.name == "Test")
    }
}
```

## Performance Tips

1. **Use `flowOn` for IO operations**
2. **Cache expensive computations with `shareIn` / `stateIn`**
3. **Avoid collecting flows in composition - use `collectAsStateWithLifecycle`**
4. **Use `LazyColumn` for large lists**
5. **Enable baseline profiles for faster startup**
6. **Use `remember` for stable keys in lists**

```kotlin
// Baseline profile (baseline-prof.txt)
HSPLandroidx/compose/runtime/ComposerImpl;->performRecompose()V
HSPLandroidx/compose/ui/node/LayoutNode;->performMeasure()V
HSPLandroidx/compose/ui/node/LayoutNode;->performLayout()V
```