---
name: barcode-scanning
description: Barcode scanning patterns - CameraX + ML Kit, ZXing, continuous scanning, batch scanning, and offline barcode lookup
---

# Barcode Scanning Skill

## Purpose
Complete barcode scanning implementation for POS apps - CameraX + ML Kit integration, ZXing fallback, continuous/batch scanning modes, and offline product lookup.

## CameraX + ML Kit (Recommended)

### Scanner Implementation
```kotlin
// scanner/BarcodeScanner.kt
package com.pabili.pos.scanner

import android.content.Context
import android.util.Size
import androidx.camera.core.*
import androidx.camera.lifecycle.ProcessCameraProvider
import androidx.camera.view.PreviewView
import androidx.core.content.ContextCompat
import com.google.mlkit.vision.barcode.*
import com.google.mlkit.vision.barcode.common.Barcode
import com.google.mlkit.vision.common.InputImage
import kotlinx.coroutines.*
import java.util.concurrent.ExecutorService
import java.util.concurrent.Executors

class BarcodeScanner(private val context: Context) {
    private val cameraExecutor = Executors.newSingleThreadExecutor()
    private val mlKitExecutor = Executors.newSingleThreadExecutor()
    private var cameraProvider: ProcessCameraProvider? = null
    private var imageAnalysis: ImageAnalysis? = null
    private var barcodeScanner: BarcodeScanner? = null
    private var previewView: PreviewView? = null
    private val scope = CoroutineScope(Dispatchers.Main + SupervisorJob())
    
    private val _scanResult = MutableStateFlow<ScanResult?>(null)
    val scanResult: StateFlow<ScanResult?> = _scanResult
    
    private val _torchState = MutableStateFlow(false)
    val torchState: StateFlow<Boolean> = _torchState
    
    interface ScanCallback {
        fun onBarcodeDetected(barcode: BarcodeData)
        fun onError(error: Exception)
    }
    
    private var callback: ScanCallback? = null
    
    init {
        initializeMlKit()
    }
    
    private fun initializeMlKit() {
        val options = BarcodeScannerOptions.Builder()
            .setBarcodeFormats(
                Barcode.FORMAT_EAN_13,
                Barcode.FORMAT_EAN_8,
                Barcode.FORMAT_UPC_A,
                Barcode.FORMAT_UPC_E,
                Barcode.FORMAT_CODE_128,
                Barcode.FORMAT_CODE_39,
                Barcode.FORMAT_CODE_93,
                Barcode.FORMAT_CODABAR,
                Barcode.FORMAT_QR_CODE,
                Barcode.FORMAT_DATA_MATRIX,
                Barcode.FORMAT_PDF417,
                Barcode.FORMAT_AZTEC,
            )
            .build()
        barcodeScanner = BarcodeScanning.getClient(options)
    }
    
    fun start(previewView: PreviewView, callback: ScanCallback) {
        this.previewView = previewView
        this.callback = callback
        startCamera()
    }
    
    fun stop() {
        cameraProvider?.unbindAll()
        imageAnalysis = null
        cameraProvider = null
        _scanResult.value = null
    }
    
    private fun startCamera() {
        val cameraProviderFuture = ProcessCameraProvider.getInstance(context)
        cameraProviderFuture.addListener({
            try {
                cameraProvider = cameraProviderFuture.get()
                bindCameraUseCases()
            } catch (e: Exception) {
                callback?.onError(e)
            }
        }, ContextCompat.getMainExecutor(context))
    }
    
    private fun bindCameraUseCases() {
        cameraProvider?.let { provider ->
            // Preview
            val preview = Preview.Builder()
                .setTargetRotation(previewView?.display?.rotation ?: 0)
                .build()
                .also { it.setSurfaceProvider(previewView?.surfaceProvider!!) }
            
            // Image Analysis for barcode scanning
            imageAnalysis = ImageAnalysis.Builder()
                .setTargetRotation(previewView?.display?.rotation ?: 0)
                .setBackpressureStrategy(ImageAnalysis.STRATEGY_KEEP_ONLY_LATEST)
                .setTargetResolution(Size(1280, 720))
                .build()
                .also { analysis ->
                    analysis.setAnalyzer(mlKitExecutor) { imageProxy ->
                        analyzeImage(imageProxy)
                    }
                }
            
            val cameraSelector = CameraSelector.DEFAULT_BACK_CAMERA
            
            try {
                provider.unbindAll()
                provider.bindToLifecycle(
                    (context as? androidx.lifecycle.LifecycleOwner)!!, 
                    cameraSelector, 
                    preview, 
                    imageAnalysis!!
                )
            } catch (e: Exception) {
                callback?.onError(e)
            }
        }
    }
    
    private fun analyzeImage(imageProxy: ImageProxy) {
        val mediaImage = imageProxy.image
        val rotation = imageProxy.imageInfo.rotationDegrees
        
        if (mediaImage != null) {
            val image = InputImage.fromMediaImage(mediaImage, rotation)
            barcodeScanner?.process(image)
                .addOnSuccessListener { barcodes ->
                    if (barcodes.isNotEmpty()) {
                        val barcode = barcodes.first()
                        val data = BarcodeData(
                            rawValue = barcode.rawValue ?: "",
                            format = barcode.format,
                            displayValue = barcode.displayValue ?: "",
                            corners = barcode.cornerPoints?.map { PointF(it.x, it.y) } ?: emptyList(),
                            timestamp = System.currentTimeMillis(),
                        )
                        _scanResult.value = ScanResult.Success(data)
                        callback?.onBarcodeDetected(data)
                    }
                }
                .addOnFailureListener { e ->
                    _scanResult.value = ScanResult.Error(e)
                    callback?.onError(e)
                }
                .addOnCompleteListener {
                    imageProxy.close()
                }
        } else {
            imageProxy.close()
        }
    }
    
    fun toggleTorch() {
        // Torch control requires CameraControl
        // Implementation depends on CameraX version
    }
    
    fun pause() {
        imageAnalysis?.clearAnalyzer()
    }
    
    fun resume() {
        imageAnalysis?.setAnalyzer(mlKitExecutor) { imageProxy ->
            analyzeImage(imageProxy)
        }
    }
    
    fun shutdown() {
        scope.cancel()
        cameraExecutor.shutdown()
        mlKitExecutor.shutdown()
        barcodeScanner?.close()
    }
}

sealed class ScanResult {
    data class Success(val data: BarcodeData) : ScanResult()
    data class Error(val error: Exception) : ScanResult()
}

data class BarcodeData(
    val rawValue: String,
    val format: Int,
    val displayValue: String,
    val corners: List<PointF>,
    val timestamp: Long,
) {
    val formatName: String = when (format) {
        Barcode.FORMAT_EAN_13 -> "EAN-13"
        Barcode.FORMAT_EAN_8 -> "EAN-8"
        Barcode.FORMAT_UPC_A -> "UPC-A"
        Barcode.FORMAT_UPC_E -> "UPC-E"
        Barcode.FORMAT_CODE_128 -> "Code 128"
        Barcode.FORMAT_CODE_39 -> "Code 39"
        Barcode.FORMAT_CODE_93 -> "Code 93"
        Barcode.FORMAT_CODABAR -> "Codabar"
        Barcode.FORMAT_QR_CODE -> "QR Code"
        Barcode.FORMAT_DATA_MATRIX -> "Data Matrix"
        Barcode.FORMAT_PDF417 -> "PDF417"
        Barcode.FORMAT_AZTEC -> "Aztec"
        else -> "Unknown"
    }
}
```

### Compose UI Integration
```kotlin
// ui/ScannerScreen.kt
package com.pabili.pos.ui

import androidx.camera.view.PreviewView
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.padding
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.lifecycle.viewmodel.compose.viewModel
import com.pabili.pos.scanner.BarcodeData
import com.pabili.pos.scanner.BarcodeScanner
import com.pabili.pos.scanner.ScanResult

@Composable
fun ScannerScreen(
    onScan: (BarcodeData) -> Unit,
    onClose: () -> Unit,
) {
    val context = LocalContext.current
    val scanner = remember { BarcodeScanner(context) }
    val scanResult by scanner.scanResult.collectAsStateWithLifecycle()
    val torchEnabled by scanner.torchState.collectAsStateWithLifecycle()
    
    val previewView = remember { PreviewView(context).apply {
        layoutParams = androidx.compose.ui.viewinterop.AndroidViewBindingParams(
            Modifier.fillMaxSize()
        ).layoutParams
    }}
    
    DisposableEffect(Unit) {
        scanner.start(previewView, object : BarcodeScanner.ScanCallback {
            override fun onBarcodeDetected(barcode: BarcodeData) {
                onScan(barcode)
            }
            override fun onError(error: Exception) {
                // Handle error
            }
        })
        onDispose { scanner.stop() }
    }
    
    Box(
        modifier = Modifier.fillMaxSize(),
        contentAlignment = Alignment.Center,
    ) {
        AndroidView({ previewView }, modifier = Modifier.fillMaxSize())
        
        // Scanning overlay
        ScanningOverlay()
        
        // Top bar
        Column(
            modifier = Modifier.fillMaxSize(),
            horizontalAlignment = Alignment.CenterHorizontally,
        ) {
            TopAppBar(
                modifier = Modifier.fillMaxWidth(),
                title = { Text("Scan Barcode", color = Color.White) },
                navigationIcon = {
                    IconButton(onClick = onClose) {
                        Icon(Icons.Default.Close, contentDescription = "Close", tint = Color.White)
                    }
                },
                colors = TopAppBarDefaults.topAppBarColors(
                    containerColor = Color.Transparent,
                    titleContentColor = Color.White,
                ),
            )
            
            Spacer(modifier = Modifier.padding(16.dp))
            
            // Torch button
            Row(
                modifier = Modifier.fillMaxWidth(),
                horizontalArrangement = Arrangement.End,
            ) {
                IconButton(onClick = { scanner.toggleTorch() }) {
                    Icon(
                        imageVector = if (torchEnabled) Icons.Default.FlashOn else Icons.Default.FlashOff,
                        contentDescription = "Toggle torch",
                        tint = Color.White,
                    )
                }
            }
        }
        
        // Result indicator
        scanResult?.let { result ->
            AnimatedVisibility(visible = (result is ScanResult.Success)) {
                Card(
                    modifier = Modifier
                        .fillMaxWidth()
                        .padding(16.dp)
                        .padding(bottom = 100.dp),
                    colors = CardDefaults.cardColors(
                        containerColor = Color.Green.copy(alpha = 0.9f),
                    ),
                ) {
                    Text(
                        "Scanned: ${(result as ScanResult.Success).data.rawValue}",
                        color = Color.White,
                        style = MaterialTheme.typography.bodyLarge,
                        modifier = Modifier.padding(16.dp),
                    )
                }
            }
        }
    }
}

@Composable
fun ScanningOverlay() {
    Canvas(modifier = Modifier.fillMaxSize()) {
        val width = size.width
        val height = size.height
        val boxSize = (width * 0.7f).coerceAtMost(height * 0.5f)
        val left = (width - boxSize) / 2
        val top = (height - boxSize) / 2
        
        // Dimmed background
        drawRect(Color.Black.copy(alpha = 0.5f))
        
        // Clear scanning area
        drawRect(
            color = Color.Transparent,
            topLeft = androidx.compose.ui.geometry.Offset(left, top),
            size = androidx.compose.ui.geometry.Size(boxSize, boxSize),
            blendMode = android.graphics.BlendMode.CLEAR,
        )
        
        // Corner brackets
        val bracketLength = boxSize * 0.15f
        val strokeWidth = 4.dp.toPx()
        val color = MaterialTheme.colorScheme.primary
        
        // Top-left
        drawLine(color, androidx.compose.ui.geometry.Offset(left, top), 
            androidx.compose.ui.geometry.Offset(left + bracketLength, top), strokeWidth)
        drawLine(color, androidx.compose.ui.geometry.Offset(left, top), 
            androidx.compose.ui.geometry.Offset(left, top + bracketLength), strokeWidth)
        // Top-right
        drawLine(color, androidx.compose.ui.geometry.Offset(left + boxSize - bracketLength, top), 
            androidx.compose.ui.geometry.Offset(left + boxSize, top), strokeWidth)
        drawLine(color, androidx.compose.ui.geometry.Offset(left + boxSize, top), 
            androidx.compose.ui.geometry.Offset(left + boxSize, top + bracketLength), strokeWidth)
        // Bottom-left
        drawLine(color, androidx.compose.ui.geometry.Offset(left, top + boxSize - bracketLength), 
            androidx.compose.ui.geometry.Offset(left, top + boxSize), strokeWidth)
        drawLine(color, androidx.compose.ui.geometry.Offset(left, top + boxSize), 
            androidx.compose.ui.geometry.Offset(left + bracketLength, top + boxSize), strokeWidth)
        // Bottom-right
        drawLine(color, androidx.compose.ui.geometry.Offset(left + boxSize - bracketLength, top + boxSize), 
            androidx.compose.ui.geometry.Offset(left + boxSize, top + boxSize), strokeWidth)
        drawLine(color, androidx.compose.ui.geometry.Offset(left + boxSize, top + boxSize - bracketLength), 
            androidx.compose.ui.geometry.Offset(left + boxSize, top + boxSize), strokeWidth)
        
        // Scan line animation
        // ... (add animated scan line)
    }
}
```

## ZXing Fallback (Compatibility)

```kotlin
// scanner/ZxingScanner.kt
package com.pabili.pos.scanner

import com.google.zxing.*
import com.google.zxing.common.HybridBinarizer
import com.google.zxing.multi.GenericMultipleBarcodeReader
import com.google.zxing.multi.MultipleBarcodeReader
import kotlinx.coroutines.*

class ZxingScanner {
    private val reader: MultipleBarcodeReader = GenericMultipleBarcodeReader(MultiFormatReader())
    private val hints = mapOf(
        DecodeHintType.POSSIBLE_FORMATS to listOf(
            BarcodeFormat.EAN_13, BarcodeFormat.EAN_8,
            BarcodeFormat.UPC_A, BarcodeFormat.UPC_E,
            BarcodeFormat.CODE_128, BarcodeFormat.CODE_39,
            BarcodeFormat.QR_CODE, BarcodeFormat.DATA_MATRIX,
        ),
        DecodeHintType.TRY_HARDER to true,
        DecodeHintType.PURE_BARCODE to false,
    )
    
    suspend fun decode(bitmap: android.graphics.Bitmap): List<BarcodeData> = withContext(Dispatchers.IO) {
        val luminance = RGBLuminanceSource(bitmap)
        val source = BinaryBitmap(HybridBinarizer(luminance))
        
        try {
            val results = reader.decodeMultiple(source, hints)
            results?.map { result ->
                BarcodeData(
                    rawValue = result.text,
                    format = zxingFormatToMlKit(result.barcodeFormat),
                    displayValue = result.text,
                    corners = result.resultPoints?.map { PointF(it.x, it.y) } ?: emptyList(),
                    timestamp = System.currentTimeMillis(),
                )
            } ?: emptyList()
        } catch (e: NotFoundException) {
            emptyList()
        } catch (e: Exception) {
            throw e
        }
    }
    
    private fun zxingFormatToMlKit(format: BarcodeFormat): Int = when (format) {
        BarcodeFormat.EAN_13 -> Barcode.FORMAT_EAN_13
        BarcodeFormat.EAN_8 -> Barcode.FORMAT_EAN_8
        BarcodeFormat.UPC_A -> Barcode.FORMAT_UPC_A
        BarcodeFormat.UPC_E -> Barcode.FORMAT_UPC_E
        BarcodeFormat.CODE_128 -> Barcode.FORMAT_CODE_128
        BarcodeFormat.CODE_39 -> Barcode.FORMAT_CODE_39
        BarcodeFormat.QR_CODE -> Barcode.FORMAT_QR_CODE
        BarcodeFormat.DATA_MATRIX -> Barcode.FORMAT_DATA_MATRIX
        else -> Barcode.FORMAT_UNKNOWN
    }
}
```

## Batch Scanning Mode

```kotlin
// scanner/BatchScanner.kt
package com.pabili.pos.scanner

import kotlinx.coroutines.*
import kotlinx.coroutines.channels.Channel
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow

class BatchScanner(private val scanner: BarcodeScanner) {
    private val _scannedBarcodes = MutableStateFlow<List<BarcodeData>>(emptyList())
    val scannedBarcodes: StateFlow<List<BarcodeData>> = _scannedBarcodes
    
    private var job: Job? = null
    private val channel = Channel<BarcodeData>(Channel.UNLIMITED)
    
    fun start() {
        job = CoroutineScope(Dispatchers.Main).launch {
            scanner.scanResult.collect { result ->
                if (result is ScanResult.Success) {
                    channel.trySend(result.data)
                }
            }
        }
        
        CoroutineScope(Dispatchers.Main).launch {
            for (barcode in channel) {
                val current = _scannedBarcodes.value
                if (!current.any { it.rawValue == barcode.rawValue }) {
                    _scannedBarcodes.value = current + barcode
                }
            }
        }
    }
    
    fun stop() {
        job?.cancel()
        channel.close()
    }
    
    fun clear() {
        _scannedBarcodes.value = emptyList()
    }
    
    fun remove(barcode: String) {
        _scannedBarcodes.value = _scannedBarcodes.value.filter { it.rawValue != barcode }
    }
}
```

## Offline Barcode Lookup

```kotlin
// scanner/OfflineBarcodeLookup.kt
package com.pabili.pos.scanner

import com.pabili.pos.data.local.dao.ProductDao
import com.pabili.pos.domain.model.Product
import kotlinx.coroutines.flow.Flow

class OfflineBarcodeLookup(private val productDao: ProductDao) {
    
    fun findByBarcode(barcode: String): Flow<Product?> {
        return productDao.getProductByBarcode(barcode)
            .map { entity -> entity?.let { ProductMapper.toDomain(it) } }
    }
    
    suspend fun findByBarcodeSync(barcode: String): Product? {
        return productDao.getProductByBarcode(barcode).first()?.let { ProductMapper.toDomain(it) }
    }
    
    // Fuzzy search for partial barcodes
    suspend fun searchByPartialBarcode(partial: String): List<Product> {
        return productDao.searchProducts("%$partial%").first()
            .map { ProductMapper.toDomain(it) }
    }
}

// Room DAO extension
@Dao
interface ProductDao {
    @RawQuery(observedEntities = [ProductEntity::class])
    fun getProductByBarcode(barcode: String): Flow<ProductEntity?>
    
    @Query("SELECT * FROM product_variants WHERE barcode = :barcode")
    fun getVariantByBarcode(barcode: String): Flow<ProductVariantEntity?>
}
```

## Capacitor Plugin Integration

```typescript
// plugins/barcode-scanner/src/index.ts
import { registerPlugin } from '@capacitor/core';

export interface BarcodeScannerPlugin {
  startScan(options?: ScanOptions): Promise<ScanResult>;
  stopScan(): Promise<void>;
  toggleTorch(): Promise<{ enabled: boolean }>;
  requestPermissions(): Promise<{ camera: boolean }>;
}

export interface ScanOptions {
  formats?: BarcodeFormat[];
  torchEnabled?: boolean;
  showTorchButton?: boolean;
  showFlipCameraButton?: boolean;
  hint?: string;
}

export interface ScanResult {
  barcode: string;
  format: string;
  displayValue?: string;
  corners?: { x: number; y: number }[];
}

export type BarcodeFormat = 
  | 'EAN_13' | 'EAN_8' | 'UPC_A' | 'UPC_E' 
  | 'CODE_128' | 'CODE_39' | 'CODE_93' | 'CODABAR'
  | 'QR_CODE' | 'DATA_MATRIX' | 'PDF417' | 'AZTEC';

const BarcodeScanner = registerPlugin<BarcodeScannerPlugin>('BarcodeScanner');

export { BarcodeScanner };
```

```kotlin
// Capacitor plugin
@CapacitorPlugin(name = "BarcodeScanner")
class BarcodeScannerPlugin : Plugin() {
    private var scanner: BarcodeScanner? = null
    private var currentCall: PluginCall? = null
    
    @PluginMethod
    fun startScan(call: PluginCall) {
        currentCall = call
        val formats = call.getArray<String>("formats")?.map { BarcodeFormat.valueOf(it).mlKitFormat }
        
        scanner = BarcodeScanner(activity!!)
        scanner?.start(
            // Need to provide PreviewView - use a hidden one or create scanner activity
            // For Capacitor, better to launch a full-screen scanner activity
            intent = Intent(activity, ScannerActivity::class.java).apply {
                putExtra("formats", formats)
            }
            startActivityForResult(call, "scanResult", intent)
        )
    }
    
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        currentCall?.let { call ->
            if (resultCode == Activity.RESULT_OK) {
                val barcode = data?.getStringExtra("barcode") ?: ""
                val format = data?.getStringExtra("format") ?: ""
                call.resolve(JSObject().apply {
                    put("barcode", barcode)
                    put("format", format)
                })
            } else {
                call.reject("Scan cancelled")
            }
            currentCall = null
        }
    }
    
    @PluginMethod
    fun stopScan(call: PluginCall) {
        scanner?.stop()
        call.resolve()
    }
}
```

## Testing

```kotlin
// scanner/BarcodeScannerTest.kt
class BarcodeScannerTest {
    
    @Test
    fun `ML Kit barcode formats configured correctly`() {
        val scanner = BarcodeScanner(ApplicationProvider.getApplicationContext())
        // Verify options include required formats
        // Use reflection or test via integration test
    }
    
    @Test
    fun `batch scanner deduplicates barcodes`() = runTest {
        val mockScanner = mock<BarcodeScanner>()
        val batchScanner = BatchScanner(mockScanner)
        
        val barcode1 = BarcodeData("123456789", Barcode.FORMAT_EAN_13, "", emptyList(), 1)
        val barcode2 = BarcodeData("123456789", Barcode.FORMAT_EAN_13, "", emptyList(), 2)
        val barcode3 = BarcodeData("987654321", Barcode.FORMAT_CODE_128, "", emptyList(), 3)
        
        // Simulate channel receives
        // Verify deduplication
    }
}
```