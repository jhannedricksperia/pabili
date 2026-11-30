---
name: android-native-integration
description: Android native integration patterns - Kotlin, JNI, platform channels, foreground services, and hardware access
---

# Android Native Integration Skill

## Purpose
Deep Android platform integration for Capacitor/Flutter/React Native apps - native modules, hardware access, and platform-specific features.

## Kotlin Native Modules (Capacitor)

### Plugin Structure
```
my-plugin/
├── android/
│   ├── src/main/
│   │   ├── java/com/example/myplugin/
│   │   │   └── MyPlugin.kt
│   │   └── AndroidManifest.xml
│   ├── build.gradle.kts
│   └── my-plugin.gradle
├── ios/
│   └── Plugin/
│       └── MyPlugin.swift
├── src/
│   └── index.ts
├── package.json
└── capacitor.config.json
```

### Kotlin Plugin Implementation
```kotlin
// android/src/main/java/com/pabili/ScannerPlugin.kt
package com.pabili

import android.Manifest
import android.content.pm.PackageManager
import android.os.Bundle
import androidx.core.content.ContextCompat
import com.getcapacitor.*
import com.google.mlkit.vision.barcode.BarcodeScanning
import com.google.mlkit.vision.barcode.BarcodeScanner
import com.google.mlkit.vision.barcode.common.Barcode
import com.google.mlkit.vision.common.InputImage

@CapacitorPlugin(name = "BarcodeScanner")
class BarcodeScannerPlugin : Plugin() {
    
    private var barcodeScanner: BarcodeScanner? = null
    private var cameraExecutor = Executors.newSingleThreadExecutor()
    
    override fun load() {
        // Initialize ML Kit barcode scanner
        val options = BarcodeScannerOptions.Builder()
            .setBarcodeFormats(Barcode.FORMAT_ALL_FORMATS)
            .build()
        barcodeScanner = BarcodeScanning.getClient(options)
    }
    
    @PluginMethod
    fun checkPermissions(call: PluginCall) {
        val cameraPermission = ContextCompat.checkSelfPermission(
            activity!!, Manifest.permission.CAMERA
        )
        call.resolve(JSObject().put("camera", cameraPermission == PackageManager.PERMISSION_GRANTED))
    }
    
    @PluginMethod
    fun requestPermissions(call: PluginCall) {
        val permissions = arrayOf(Manifest.permission.CAMERA)
        requestPermissions(call, "cameraPermissionCallback", permissions)
    }
    
    @PluginMethod
    fun scan(call: PluginCall) {
        // Check permission
        if (ContextCompat.checkSelfPermission(activity!!, Manifest.permission.CAMERA) 
            != PackageManager.PERMISSION_GRANTED) {
            call.reject("Camera permission required")
            return
        }
        
        // Launch scanner activity
        val intent = Intent(activity, ScannerActivity::class.java)
        startActivityForResult(call, "scanResult", intent)
    }
    
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        // Handle result via saved call
    }
    
    // Internal scanner activity using CameraX + ML Kit
}

// ScannerActivity.kt
class ScannerActivity : AppCompatActivity() {
    private lateinit var previewView: PreviewView
    private var barcodeScanner: BarcodeScanner? = null
    private var cameraExecutor = Executors.newSingleThreadExecutor()
    
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        setContentView(R.layout.activity_scanner)
        
        previewView = findViewById(R.id.previewView)
        startCamera()
    }
    
    private fun startCamera() {
        val cameraProviderFuture = ProcessCameraProvider.getInstance(this)
        cameraProviderFuture.addListener({
            val cameraProvider = cameraProviderFuture.get()
            bindCamera(cameraProvider)
        }, ContextCompat.getMainExecutor(this))
    }
    
    private fun bindCamera(cameraProvider: ProcessCameraProvider) {
        val preview = Preview.Builder().build().also {
            it.setSurfaceProvider(previewView.surfaceProvider)
        }
        
        val imageAnalysis = ImageAnalysis.Builder()
            .setTargetRotation(previewView.display.rotation)
            .setBackpressureStrategy(ImageAnalysis.STRATEGY_KEEP_ONLY_LATEST)
            .build().also {
                it.setAnalyzer(cameraExecutor) { imageProxy ->
                    analyzeImage(imageProxy)
                }
            }
        
        val cameraSelector = CameraSelector.DEFAULT_BACK_CAMERA
        cameraProvider.bindToLifecycle(this, cameraSelector, preview, imageAnalysis)
    }
    
    private fun analyzeImage(imageProxy: ImageProxy) {
        val mediaImage = imageProxy.image
        val imageRotation = imageProxy.imageInfo.rotationDegrees
        
        if (mediaImage != null) {
            val image = InputImage.fromMediaImage(mediaImage, imageRotation)
            barcodeScanner?.process(image)
                .addOnSuccessListener { barcodes ->
                    if (barcodes.isNotEmpty()) {
                        val barcode = barcodes.first()
                        returnResult(barcode.rawValue!!)
                    }
                }
                .addOnCompleteListener {
                    imageProxy.close()
                }
        } else {
            imageProxy.close()
        }
    }
    
    private fun returnResult(barcode: String) {
        val intent = Intent().putExtra("barcode", barcode)
        setResult(Activity.RESULT_OK, intent)
        finish()
    }
}
```

### TypeScript Bridge
```typescript
// src/index.ts
import { registerPlugin, PluginResult } from '@capacitor/core';

export interface BarcodeScannerPlugin {
  checkPermissions(): Promise<{ camera: boolean }>;
  requestPermissions(): Promise<{ camera: boolean }>;
  scan(): Promise<{ barcode: string }>;
}

const BarcodeScanner = registerPlugin<BarcodeScannerPlugin>('BarcodeScanner');

export { BarcodeScanner };
```

## Foreground Services (Long-running Tasks)

### Service Implementation
```kotlin
// android/src/main/java/com/pabili/SyncForegroundService.kt
package com.pabili

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.Service
import android.content.Intent
import android.os.Build
import android.os.IBinder
import androidx.core.app.NotificationCompat
import kotlinx.coroutines.*

class SyncForegroundService : Service() {
    private val CHANNEL_ID = "sync_channel"
    private val NOTIFICATION_ID = 1001
    private var scope = CoroutineScope(Dispatchers.IO)
    
    override fun onCreate() {
        super.onCreate()
        createNotificationChannel()
    }
    
    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        val notification = createNotification("Syncing data...")
        startForeground(NOTIFICATION_ID, notification)
        
        scope.launch {
            try {
                performSync()
                stopSelf()
            } catch (e: Exception) {
                updateNotification("Sync failed: ${e.message}")
                stopSelf()
            }
        }
        
        return START_NOT_STICKY
    }
    
    private fun performSync() {
        // Your sync logic here
        // Use suspend functions, Room, Retrofit, etc.
        val repository = SyncRepository()
        repository.syncAll()
        
        // Update progress
        for (i in 1..10) {
            delay(1000)
            updateNotification("Syncing... ${i * 10}%")
        }
    }
    
    private fun createNotificationChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                CHANNEL_ID,
                "Data Sync",
                NotificationManager.IMPORTANCE_LOW
            ).apply {
                description = "Background data synchronization"
                setShowBadge(false)
            }
            val manager = getSystemService(NotificationManager::class.java)
            manager.createNotificationChannel(channel)
        }
    }
    
    private fun createNotification(content: String): Notification {
        return NotificationCompat.Builder(this, CHANNEL_ID)
            .setContentTitle("Pabili POS")
            .setContentText(content)
            .setSmallIcon(R.drawable.ic_sync)
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .build()
    }
    
    private fun updateNotification(content: String) {
        val notification = createNotification(content)
        val manager = getSystemService(NotificationManager::class.java)
        manager.notify(NOTIFICATION_ID, notification)
    }
    
    override fun onBind(intent: Intent?): IBinder? = null
    
    override fun onDestroy() {
        scope.cancel()
        super.onDestroy()
    }
}
```

### Manifest Registration
```xml
<!-- android/src/main/AndroidManifest.xml -->
<service
    android:name=".SyncForegroundService"
    android:foregroundServiceType="dataSync"
    android:exported="false" />
```

### Starting from Capacitor
```typescript
// plugins/sync-service/src/index.ts
import { registerPlugin } from '@capacitor/core';

export interface SyncServicePlugin {
  startSync(): Promise<void>;
  stopSync(): Promise<void>;
  getStatus(): Promise<{ isRunning: boolean; progress: number }>;
}

const SyncService = registerPlugin<SyncServicePlugin>('SyncService');

export { SyncService };
```

```kotlin
// SyncServicePlugin.kt
@PluginMethod
fun startSync(call: PluginCall) {
    val intent = Intent(activity, SyncForegroundService::class.java)
    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
        activity.startForegroundService(intent)
    } else {
        activity.startService(intent)
    }
    call.resolve()
}

@PluginMethod
fun stopSync(call: PluginCall) {
    val intent = Intent(activity, SyncForegroundService::class.java)
    activity.stopService(intent)
    call.resolve()
}
```

## WorkManager (Deferred Background Work)

### Worker Implementation
```kotlin
// Periodic sync worker
class PeriodicSyncWorker(
    context: Context,
    params: WorkerParameters
) : CoroutineWorker(context, params) {
    
    override suspend fun doWork(): Result {
        return try {
            val repository = SyncRepository()
            val result = repository.syncAll()
            
            if (result.success) {
                Result.success()
            } else {
                Result.retry()
            }
        } catch (e: Exception) {
            Result.failure()
        }
    }
}

// One-time backup worker
class BackupWorker(
    context: Context,
    params: WorkerParameters
) : CoroutineWorker(context, params) {
    
    override suspend fun doWork(): Result {
        val backupType = params.inputData.getString("type") ?: "full"
        val repository = BackupRepository()
        
        return try {
            when (backupType) {
                "full" -> repository.fullBackup()
                "incremental" -> repository.incrementalBackup()
                else -> throw IllegalArgumentException("Unknown backup type")
            }
            Result.success()
        } catch (e: Exception) {
            Result.retry()
        }
    }
}
```

### Scheduling
```kotlin
// Schedule periodic sync (every 15 min when network available)
fun schedulePeriodicSync(context: Context) {
    val request = PeriodicWorkRequestBuilder<PeriodicSyncWorker>(15, TimeUnit.MINUTES)
        .setConstraints(Constraints.Builder()
            .setRequiredNetworkType(NetworkType.CONNECTED)
            .setRequiresBatteryNotLow(true)
            .build())
        .build()
    
    WorkManager.getInstance(context).enqueueUniquePeriodicWork(
        "periodic_sync",
        ExistingPeriodicWorkPolicy.KEEP,
        request
    )
}

// Schedule one-time backup
fun scheduleBackup(context: Context, type: String) {
    val data = workDataOf("type" to type)
    
    val request = OneTimeWorkRequestBuilder<BackupWorker>()
        .setInputData(data)
        .setConstraints(Constraints.Builder()
            .setRequiredNetworkType(NetworkType.UNMETERED)
            .setRequiresCharging(true)
            .build())
        .build()
    
    WorkManager.getInstance(context).enqueue(request)
}
```

## Hardware Access

### USB/Serial (Thermal Printer)
```kotlin
// USB Thermal Printer
class UsbPrinterManager(private val context: Context) {
    private var connection: UsbDeviceConnection? = null
    private var device: UsbDevice? = null
    
    fun getAvailablePrinters(): List<UsbDevice> {
        val manager = context.getSystemService(Context.USB_SERVICE) as UsbManager
        return manager.deviceList.values.filter { isPrinter(it) }.toList()
    }
    
    private fun isPrinter(device: UsbDevice): Boolean {
        // Common thermal printer VID/PID
        return (device.vendorId == 0x0483 && device.productId == 0x5740) || // Common
               (device.vendorId == 0x0416 && device.productId == 0x5011) || // Star
               (device.vendorId == 0x04B8 && device.productId == 0x0202)    // Epson
    }
    
    fun connect(device: UsbDevice): Boolean {
        val manager = context.getSystemService(Context.USB_SERVICE) as UsbManager
        val permissionIntent = PendingIntent.getBroadcast(context, 0, 
            Intent("USB_PERMISSION"), PendingIntent.FLAG_IMMUTABLE)
        
        manager.requestPermission(device, permissionIntent)
        
        // Wait for permission (use callback in real impl)
        this.device = device
        connection = manager.openDevice(device)
        return connection != null
    }
    
    fun print(data: ByteArray): Boolean {
        return connection?.let { conn ->
            val intf = device?.getInterface(0) ?: return false
            val endpoint = intf.getEndpoint(0) ?: return false
            
            conn.claimInterface(intf, true)
            val result = conn.bulkTransfer(endpoint, data, data.size, 5000) > 0
            conn.releaseInterface(intf)
            result
        } ?: false
    }
    
    fun disconnect() {
        connection?.close()
        connection = null
        device = null
    }
}

// ESC/POS Commands
object EscPos {
    fun init(): ByteArray = byteArrayOf(0x1B, 0x40) // ESC @
    fun feed(lines: Int): ByteArray = byteArrayOf(0x1B, 0x64, lines.toByte())
    fun cut(): ByteArray = byteArrayOf(0x1D, 0x56, 0x00) // GS V
    fun bold(on: Boolean): ByteArray = byteArrayOf(0x1B, 0x45, if (on) 1 else 0)
    fun align(alignment: Int): ByteArray = byteArrayOf(0x1B, 0x61, alignment.toByte()) // 0=left, 1=center, 2=right
    fun textSize(width: Int, height: Int): ByteArray = byteArrayOf(0x1D, 0x21, ((width shl 4) or height).toByte())
    fun text(text: String): ByteArray = text.toByteArray(Charsets.UTF_8)
}
```

### Bluetooth Thermal Printer
```kotlin
// Bluetooth printer using classic Bluetooth
class BluetoothPrinterManager(private val context: Context) {
    private var socket: BluetoothSocket? = null
    private val bluetoothAdapter = BluetoothAdapter.getDefaultAdapter()
    
    fun getPairedPrinters(): List<BluetoothDevice> {
        return bluetoothAdapter?.bondedDevices
            ?.filter { isPrinter(it) }
            ?.toList() ?: emptyList()
    }
    
    private fun isPrinter(device: BluetoothDevice): Boolean {
        // Filter by name or service UUID
        return device.name?.contains("Printer", true) == true ||
               device.name?.contains("POS", true) == true
    }
    
    suspend fun connect(device: BluetoothDevice): Result<Unit> {
        return try {
            val uuid = UUID.fromString("00001101-0000-1000-8000-00805F9B34FB") // SPP
            socket = device.createRfcommSocketToServiceRecord(uuid)
            socket?.connect()
            Result.success(Unit)
        } catch (e: Exception) {
            Result.failure(e)
        }
    }
    
    suspend fun print(data: ByteArray): Result<Unit> {
        return if (socket?.isConnected == true) {
            try {
                socket?.outputStream?.write(data)
                socket?.outputStream?.flush()
                Result.success(Unit)
            } catch (e: Exception) {
                Result.failure(e)
            }
        } else {
            Result.failure(IllegalStateException("Not connected"))
        }
    }
    
    fun disconnect() {
        socket?.close()
        socket = null
    }
}
```

## Platform Channels (Flutter/React Native)

### Flutter MethodChannel
```dart
// Dart side
class AndroidPrinter {
  static const MethodChannel _channel = MethodChannel('com.pabili/printer');
  
  static Future<List<PrinterDevice>> getPrinters() async {
    final result = await _channel.invokeMethod('getPrinters');
    return (result as List).map((e) => PrinterDevice.fromMap(e)).toList();
  }
  
  static Future<void> print(PrinterDevice device, String data) async {
    await _channel.invokeMethod('print', {
      'deviceId': device.id,
      'data': data,
    });
  }
}

// Android side (Kotlin)
class PrinterPlugin : FlutterPlugin, MethodCallHandler {
    private var channel: MethodChannel? = null
    
    override fun onAttachedToEngine(binding: FlutterPluginBinding) {
        channel = MethodChannel(binding.binaryMessenger, "com.pabili/printer")
        channel?.setMethodCallHandler(this)
    }
    
    override fun onMethodCall(call: MethodCall, result: Result) {
        when (call.method) {
            "getPrinters" -> {
                val printers = getAvailablePrinters()
                result.success(printers.map { it.toMap() })
            }
            "print" -> {
                val deviceId = call.argument<String>("deviceId")
                val data = call.argument<String>("data")
                printToDevice(deviceId, data)
                result.success(null)
            }
            else -> result.notImplemented()
        }
    }
}
```

## Testing

```kotlin
// Instrumented test
@RunWith(AndroidJUnit4::class)
class BarcodeScannerPluginTest {
    
    @Test
    fun testScanReturnsBarcode() {
        val plugin = BarcodeScannerPlugin()
        val context = ApplicationProvider.getApplicationContext<Context>()
        
        // Mock camera/ML Kit
        // ...
        
        val call = PluginCall("scan", JSObject(), "callbackId", null)
        plugin.scan(call)
        
        // Verify result
    }
}

// Unit test with Robolectric
@RunWith(RobolectricTestRunner::class)
class SyncForegroundServiceTest {
    
    @Test
    fun testSyncWorker() {
        val worker = PeriodicSyncWorker(
            ApplicationProvider.getApplicationContext(),
            WorkerParameters()
        )
        
        val result = worker.doWork().get()
        assertEquals(Result.success(), result)
    }
}
```