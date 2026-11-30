---
name: bluetooth-thermal-printing
description: Bluetooth thermal printer integration - ESC/POS commands, printer discovery, connection management, receipt formatting
---

# Bluetooth Thermal Printing Skill

## Purpose
Complete Bluetooth thermal printer integration for POS systems - discovery, pairing, ESC/POS command generation, receipt formatting, and error handling.

## Printer Discovery & Connection

### Android Bluetooth Manager
```kotlin
// bluetooth/BluetoothPrinterManager.kt
package com.pabili.pos.bluetooth

import android.bluetooth.BluetoothAdapter
import android.bluetooth.BluetoothDevice
import android.bluetooth.BluetoothSocket
import android.content.Context
import android.os.Build
import kotlinx.coroutines.*
import java.io.IOException
import java.util.UUID

class BluetoothPrinterManager(private val context: Context) {
    private val bluetoothAdapter = BluetoothAdapter.getDefaultAdapter()
    private var socket: BluetoothSocket? = null
    private var outputStream: java.io.OutputStream? = null
    private val scope = CoroutineScope(Dispatchers.IO + SupervisorJob())
    
    private val PRINTER_UUID = UUID.fromString("00001101-0000-1000-8000-00805F9B34FB") // SPP
    
    // Printer identification
    companion object {
        private val PRINTER_KEYWORDS = setOf("printer", "pos", "thermal", "receipt", "star", "epson", "bixolon", "citizen")
        private val KNOWN_VENDORS = mapOf(
            "00:11:22" to "Star Micronics",
            "00:0B:4B" to "Epson",
            "00:15:83" to "Bixolon",
            "00:1A:7D" to "Citizen",
        )
    }

    fun isBluetoothEnabled(): Boolean = bluetoothAdapter?.isEnabled == true

    fun enableBluetooth(): Boolean = bluetoothAdapter?.enable() == true

    suspend fun getPairedPrinters(): Result<List<PrinterDevice>> = try {
        val devices = bluetoothAdapter?.bondedDevices
            ?.filter { isLikelyPrinter(it) }
            ?.map { toPrinterDevice(it) }
            ?.toList() 
            ?: emptyList()
        Result.success(devices)
    } catch (e: Exception) {
        Result.failure(e)
    }

    suspend fun discoverPrinters(timeoutMs: Long = 10000): Result<List<PrinterDevice>> = suspendCancellableCoroutine { cont ->
        if (!isBluetoothEnabled()) {
            cont.resume(Result.failure(IllegalStateException("Bluetooth not enabled")))
            return@suspendCancellableCoroutine
        }

        val discoveredDevices = mutableMapOf<String, BluetoothDevice>()
        val receiver = object : android.content.BroadcastReceiver() {
            override fun onReceive(context: Context?, intent: android.content.Intent?) {
                when (intent?.action) {
                    BluetoothDevice.ACTION_FOUND -> {
                        val device = intent.getParcelableExtra<BluetoothDevice>(BluetoothDevice.EXTRA_DEVICE)
                        device?.let { discoveredDevices[it.address] = it }
                    }
                    BluetoothAdapter.ACTION_DISCOVERY_FINISHED -> {
                        val printers = discoveredDevices.values
                            .filter { isLikelyPrinter(it) }
                            .map { toPrinterDevice(it) }
                        cont.resume(Result.success(printers))
                    }
                }
            }
        }

        val filter = android.content.IntentFilter().apply {
            addAction(BluetoothDevice.ACTION_FOUND)
            addAction(BluetoothAdapter.ACTION_DISCOVERY_FINISHED)
        }
        context.registerReceiver(receiver, filter, Context.RECEIVER_NOT_EXPORTED)

        bluetoothAdapter?.startDiscovery()

        // Timeout
        scope.launch {
            delay(timeoutMs)
            bluetoothAdapter?.cancelDiscovery()
            context.unregisterReceiver(receiver)
            if (!cont.isCompleted) {
                val printers = discoveredDevices.values
                    .filter { isLikelyPrinter(it) }
                    .map { toPrinterDevice(it) }
                cont.resume(Result.success(printers))
            }
        }
    }

    private fun isLikelyPrinter(device: BluetoothDevice): Boolean {
        val name = device.name?.lowercase() ?: ""
        return PRINTER_KEYWORDS.any { name.contains(it) } || 
               KNOWN_VENDORS.keys.any { name.startsWith(it.lowercase()) }
    }

    private fun toPrinterDevice(device: BluetoothDevice): PrinterDevice = PrinterDevice(
        id = device.address,
        name = device.name ?: "Unknown Printer",
        address = device.address,
        vendor = KNOWN_VENDORS.entries.firstOrNull { device.address.startsWith(it.key) }?.value,
        bondState = device.bondState,
    )

    suspend fun connect(device: PrinterDevice): Result<Unit> = try {
        val btDevice = bluetoothAdapter?.getRemoteDevice(device.address) 
            ?: return Result.failure(IllegalArgumentException("Device not found"))
        
        socket = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            btDevice.createInsecureRfcommSocketToServiceRecord(PRINTER_UUID)
        } else {
            btDevice.createRfcommSocketToServiceRecord(PRINTER_UUID)
        }
        
        socket?.connect()
        outputStream = socket?.outputStream
        
        Result.success(Unit)
    } catch (e: Exception) {
        disconnect()
        Result.failure(e)
    }

    fun isConnected(): Boolean = socket?.isConnected == true

    suspend fun print(data: ByteArray): Result<Unit> = try {
        if (!isConnected()) return Result.failure(IllegalStateException("Not connected"))
        
        outputStream?.write(data)
        outputStream?.flush()
        Result.success(Unit)
    } catch (e: IOException) {
        disconnect()
        Result.failure(e)
    }

    fun disconnect() {
        try { outputStream?.close() } catch (_: Exception) {}
        try { socket?.close() } catch (_: Exception) {}
        outputStream = null
        socket = null
    }
}

data class PrinterDevice(
    val id: String,
    val name: String,
    val address: String,
    val vendor: String? = null,
    val bondState: Int = BluetoothDevice.BOND_NONE,
)
```

### Connection State Management
```kotlin
// bluetooth/PrinterConnectionState.kt
package com.pabili.pos.bluetooth

import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow

class PrinterConnectionManager(private val manager: BluetoothPrinterManager) {
    private val _state = MutableStateFlow<ConnectionState>(ConnectionState.Disconnected)
    val state: StateFlow<ConnectionState> = _state

    private var currentDevice: PrinterDevice? = null

    suspend fun connect(device: PrinterDevice): Result<Unit> {
        _state.value = ConnectionState.Connecting
        currentDevice = device
        
        return manager.connect(device).onSuccess {
            _state.value = ConnectionState.Connected(device)
        }.onFailure { e ->
            _state.value = ConnectionState.Error(e.message ?: "Connection failed")
            Result.failure(e)
        }
    }

    fun disconnect() {
        manager.disconnect()
        currentDevice = null
        _state.value = ConnectionState.Disconnected
    }

    suspend fun print(data: ByteArray): Result<Unit> {
        if (_state.value !is ConnectionState.Connected) {
            return Result.failure(IllegalStateException("Printer not connected"))
        }
        return manager.print(data)
    }
}

sealed interface ConnectionState {
    data class Connected(val device: PrinterDevice) : ConnectionState
    object Disconnected : ConnectionState
    object Connecting : ConnectionState
    data class Error(val message: String) : ConnectionState
}
```

## ESC/POS Command Generation

### Command Builder
```kotlin
// escpos/EscPosCommands.kt
package com.pabili.pos.escpos

import java.nio.charset.Charset

class EscPosBuilder(private val encoding: Charset = Charset.forName("UTF-8")) {
    private val buffer = java.io.ByteArrayOutputStream()

    // Initialization
    fun init(): EscPosBuilder = apply { writeBytes(0x1B, 0x40) } // ESC @
    fun selectPrintMode(mode: Int): EscPosBuilder = apply { writeBytes(0x1B, 0x21, mode) } // ESC !

    // Text formatting
    fun bold(on: Boolean): EscPosBuilder = apply { writeBytes(0x1B, 0x45, if (on) 1 else 0) } // ESC E
    fun underline(mode: Int): EscPosBuilder = apply { writeBytes(0x1B, 0x2D, mode) } // ESC - (0=off, 1=on, 2=double)
    fun emphasize(on: Boolean): EscPosBuilder = apply { writeBytes(0x1B, 0x47, if (on) 1 else 0) } // ESC G
    fun invert(on: Boolean): EscPosBuilder = apply { writeBytes(0x1D, 0x42, if (on) 1 else 0) } // GS B
    fun fontSize(width: Int, height: Int): EscPosBuilder = apply { 
        writeBytes(0x1D, 0x21, ((width - 1) shl 4) or (height - 1)) 
    } // GS !
    fun font(font: Int): EscPosBuilder = apply { writeBytes(0x1B, 0x4D, font) } // ESC M (0=Font A, 1=Font B)

    // Alignment
    fun alignLeft(): EscPosBuilder = apply { writeBytes(0x1B, 0x61, 0x00) } // ESC a
    fun alignCenter(): EscPosBuilder = apply { writeBytes(0x1B, 0x61, 0x01) }
    fun alignRight(): EscPosBuilder = apply { writeBytes(0x1B, 0x61, 0x02) }

    // Line spacing
    fun lineSpacing(spacing: Int): EscPosBuilder = apply { writeBytes(0x1B, 0x33, spacing) } // ESC 3
    fun defaultLineSpacing(): EscPosBuilder = apply { writeBytes(0x1B, 0x32) } // ESC 2

    // Text output
    fun text(text: String): EscPosBuilder = apply { write(text.toByteArray(encoding)) }
    fun textln(text: String): EscPosBuilder = apply { 
        write(text.toByteArray(encoding))
        writeBytes(0x0A) // LF
    }
    fun feed(lines: Int): EscPosBuilder = apply { 
        writeBytes(0x1B, 0x64, lines) // ESC d
    }
    fun feedToMark(): EscPosBuilder = apply { writeBytes(0x1B, 0x4A) } // ESC J

    // Barcode
    fun barcode(
        data: String,
        type: BarcodeType = BarcodeType.CODE128,
        width: Int = 2,
        height: Int = 162,
        hriPosition: HriPosition = HriPosition.BELOW,
    ): EscPosBuilder = apply {
        writeBytes(0x1D, 0x68, height) // GS h
        writeBytes(0x1D, 0x77, width)  // GS w
        writeBytes(0x1D, 0x48, hriPosition.value) // GS H
        writeBytes(0x1D, 0x6B, type.value, data.length) // GS k
        write(data.toByteArray(encoding))
    }

    // QR Code
    fun qrCode(
        data: String,
        model: Int = 2,
        size: Int = 3, // 1-8
        errorCorrection: QrErrorCorrection = QrErrorCorrection.M,
    ): EscPosBuilder = apply {
        writeBytes(0x1D, 0x28, 0x6B, 0x04, 0x00, 0x31, 0x41, model, 0x00) // GS ( k
        writeBytes(0x1D, 0x28, 0x6B, 0x03, 0x00, 0x31, 0x43, errorCorrection.value) // GS ( k
        writeBytes(0x1D, 0x28, 0x6B, 0x03, 0x00, 0x31, 0x44, size) // GS ( k
        
        val dataBytes = data.toByteArray(encoding)
        val len = dataBytes.size + 3
        writeBytes(0x1D, 0x28, 0x6B, len and 0xFF, len ushr 8, 0x31, 0x50, 0x30)
        write(dataBytes)
        
        writeBytes(0x1D, 0x28, 0x6B, 0x03, 0x00, 0x31, 0x51, 0x30) // GS ( k - print
    }

    // Cut paper
    fun cut(partial: Boolean = true): EscPosBuilder = apply {
        writeBytes(0x1D, 0x56, if (partial) 0x01 else 0x00) // GS V
    }

    // Cash drawer
    fun kickDrawer(pin: Int = 0): EscPosBuilder = apply {
        // Pin 2: 0x00, Pin 5: 0x01
        writeBytes(0x1B, 0x70, pin, 25, 250) // ESC p
    }

    // Beep
    fun beep(times: Int = 1, duration: Int = 50): EscPosBuilder = apply {
        repeat(times) {
            writeBytes(0x1B, 0x42, duration, 50) // ESC B
        }
    }

    // Image (raster)
    fun image(bitmap: android.graphics.Bitmap, align: Alignment = Alignment.LEFT): EscPosBuilder {
        val width = bitmap.width
        val height = bitmap.height
        val bytesPerLine = (width + 7) / 8
        
        // Convert to 1-bit
        val pixels = IntArray(width * height)
        bitmap.getPixels(pixels, 0, width, 0, 0, width, height)
        
        val rasterData = ByteArray(bytesPerLine * height)
        for (y in 0 until height) {
            for (x in 0 until width) {
                val pixel = pixels[y * width + x]
                val gray = (0.299 * ((pixel shr 16) and 0xFF) + 
                           0.587 * ((pixel shr 8) and 0xFF) + 
                           0.114 * (pixel and 0xFF)).toInt()
                if (gray < 128) { // Black
                    val byteIndex = y * bytesPerLine + (x / 8)
                    val bitIndex = 7 - (x % 8)
                    rasterData[byteIndex] = (rasterData[byteIndex] or (1 shl bitIndex)).toByte()
                }
            }
        }
        
        // GS v 0 - Raster bit image
        writeBytes(0x1D, 0x76, 0x30, 0x00)
        writeBytes(bytesPerLine and 0xFF, bytesPerLine ushr 8)
        writeBytes(height and 0xFF, height ushr 8)
        write(rasterData)
        
        return this
    }

    fun build(): ByteArray = buffer.toByteArray()

    private fun writeBytes(vararg bytes: Int) {
        buffer.write(bytes.map { it.toByte() }.toByteArray())
    }
    
    private fun write(bytes: ByteArray) {
        buffer.write(bytes)
    }
}

// Enums
enum class BarcodeType(val value: Int) {
    UPC_A(0x41), UPC_E(0x42), EAN13(0x43), EAN8(0x44),
    CODE39(0x45), ITF(0x46), CODABAR(0x47), CODE93(0x48),
    CODE128(0x49), CODE128_AUTO(0x50),
}

enum class HriPosition(val value: Int) {
    NONE(0), ABOVE(1), BELOW(2), BOTH(3),
}

enum class QrErrorCorrection(val value: Int) {
    L(0x30), M(0x31), Q(0x32), H(0x33),
}

enum class Alignment { LEFT, CENTER, RIGHT }
```

## Receipt Formatting

### Receipt Builder
```kotlin
// receipt/ReceiptBuilder.kt
package com.pabili.pos.receipt

import com.pabili.pos.escpos.EscPosBuilder
import com.pabili.pos.domain.model.*
import java.text.NumberFormat
import java.util.Locale

class ReceiptBuilder(private val escPos: EscPosBuilder = EscPosBuilder()) {
    private val currencyFormat = NumberFormat.getCurrencyInstance(Locale("en", "PH")).apply {
        currency = java.util.Currency.getInstance("PHP")
        minimumFractionDigits = 2
        maximumFractionDigits = 2
    }

    fun buildHeader(store: StoreInfo): ReceiptBuilder = escPos.apply {
        init()
        alignCenter()
        bold(true)
        fontSize(2, 2)
        textln(store.name)
        bold(false)
        fontSize(1, 1)
        textln(store.address)
        textln("Tel: ${store.phone}")
        textln("TIN: ${store.tin}")
        feed(1)
        textln("=" * 42)
        feed(1)
    }

    fun buildSaleHeader(sale: SaleInfo): ReceiptBuilder = escPos.apply {
        alignLeft()
        textln("SALES INVOICE")
        textln("Invoice #: ${sale.invoiceNumber}")
        textln("Date: ${formatDate(sale.date)}")
        textln("Cashier: ${sale.cashierName}")
        if (sale.customerName != null) textln("Customer: ${sale.customerName}")
        textln("-" * 42)
        feed(1)
    }

    fun buildItems(items: List<SaleItem>): ReceiptBuilder = escPos.apply {
        // Header
        bold(true)
        textln(sprintf("%-20s %6s %8s", "ITEM", "QTY", "AMOUNT"))
        bold(false)
        textln("-" * 42)
        
        items.forEach { item ->
            val name = if (item.name.length > 20) item.name.substring(0, 20) else item.name
            textln(sprintf("%-20s %6d %8s", name, item.quantity, currencyFormat.format(item.totalAmount)))
            
            if (item.discount > 0) {
                textln(sprintf("%-20s %6s %8s", "  Discount", "", "-${currencyFormat.format(item.discount)}"))
            }
            if (item.variantName != null) {
                textln(sprintf("%-20s", "  ${item.variantName}"))
            }
        }
        
        textln("-" * 42)
        feed(1)
    }

    fun buildTotals(totals: SaleTotals): ReceiptBuilder = escPos.apply {
        alignRight()
        textln(sprintf("%-28s %12s", "Subtotal:", currencyFormat.format(totals.subtotal)))
        
        if (totals.discount > 0) {
            textln(sprintf("%-28s %12s", "Less Discount:", "-${currencyFormat.format(totals.discount)}"))
        }
        
        textln(sprintf("%-28s %12s", "Net Sales:", currencyFormat.format(totals.netSales)))
        textln(sprintf("%-28s %12s", "VAT (12%):", currencyFormat.format(totals.vat)))
        
        if (totals.vatExempt > 0) {
            textln(sprintf("%-28s %12s", "VAT Exempt:", currencyFormat.format(totals.vatExempt)))
        }
        
        if (totals.serviceCharge > 0) {
            textln(sprintf("%-28s %12s", "Service Charge:", currencyFormat.format(totals.serviceCharge)))
        }
        
        bold(true)
        fontSize(2, 2)
        textln(sprintf("%-28s %12s", "TOTAL:", currencyFormat.format(totals.grandTotal)))
        bold(false)
        fontSize(1, 1)
        feed(1)
    }

    fun buildPayments(payments: List<PaymentInfo>): ReceiptBuilder = escPos.apply {
        alignLeft()
        textln("PAYMENTS")
        textln("-" * 42)
        
        payments.forEach { payment ->
            textln(sprintf("%-20s %20s", payment.type.label, currencyFormat.format(payment.amount)))
            if (payment.change > 0) {
                textln(sprintf("%-20s %20s", "Change", currencyFormat.format(payment.change)))
            }
            if (payment.referenceNumber != null) {
                textln(sprintf("%-20s %20s", "Ref: ${payment.referenceNumber}", ""))
            }
        }
        feed(1)
    }

    fun buildFooter(store: StoreInfo): ReceiptBuilder = escPos.apply {
        alignCenter()
        textln("=" * 42)
        textln("THANK YOU FOR SHOPPING!")
        textln("Please come again")
        feed(1)
        textln("VAT Reg. No: ${store.tin}")
        textln("Permit No: ${store.permitNo ?? "N/A"}")
        textln("This serves as your official receipt")
        feed(2)
        cut()
    }

    fun build(): ByteArray = escPos.build()

    private fun formatDate(date: java.time.Instant): String = 
        java.time.format.DateTimeFormatter.ofPattern("MM/dd/yyyy hh:mm a")
            .withZone(java.time.ZoneId.systemDefault())
            .format(date)

    private fun sprintf(format: String, vararg args: Any): String = 
        String.format(Locale.getDefault(), format, *args)
}

data class StoreInfo(
    val name: String,
    val address: String,
    val phone: String,
    val tin: String,
    val permitNo: String? = null,
)

data class SaleInfo(
    val invoiceNumber: String,
    val date: java.time.Instant,
    val cashierName: String,
    val customerName: String? = null,
)

data class SaleItem(
    val name: String,
    val variantName: String? = null,
    val quantity: Int,
    val unitPrice: Double,
    val totalAmount: Double,
    val discount: Double = 0.0,
)

data class SaleTotals(
    val subtotal: Double,
    val discount: Double,
    val netSales: Double,
    val vat: Double,
    val vatExempt: Double = 0.0,
    val serviceCharge: Double = 0.0,
    val grandTotal: Double,
)

data class PaymentInfo(
    val type: PaymentType,
    val amount: Double,
    val change: Double = 0.0,
    val referenceNumber: String? = null,
)

enum class PaymentType(val label: String) {
    CASH("Cash"),
    CARD("Card"),
    GCASH("GCash"),
    MAYA("Maya"),
    CREDIT("Credit"),
    OTHER("Other"),
}
```

## Usage Example

```kotlin
// Complete print flow
class ReceiptPrintingService(
    private val connectionManager: PrinterConnectionManager,
    private val receiptBuilder: ReceiptBuilder,
) {
    suspend fun printSaleReceipt(
        store: StoreInfo,
        sale: SaleInfo,
        items: List<SaleItem>,
        totals: SaleTotals,
        payments: List<PaymentInfo>,
    ): Result<Unit> {
        val receiptData = receiptBuilder
            .buildHeader(store)
            .buildSaleHeader(sale)
            .buildItems(items)
            .buildTotals(totals)
            .buildPayments(payments)
            .buildFooter(store)
            .build()
        
        return connectionManager.print(receiptData)
    }
}

// In ViewModel
@HiltViewModel
class CheckoutViewModel @Inject constructor(
    private val printingService: ReceiptPrintingService,
    private val connectionManager: PrinterConnectionManager,
) : ViewModel() {
    private val _printState = MutableStateFlow<PrintState>(PrintState.Idle)
    val printState: StateFlow<PrintState> = _printState

    fun selectPrinter(device: PrinterDevice) {
        viewModelScope.launch {
            _printState.value = PrintState.Connecting
            connectionManager.connect(device).onSuccess {
                _printState.value = PrintState.Connected(device)
            }.onFailure { e ->
                _printState.value = PrintState.Error(e.message ?: "Connection failed")
            }
        }
    }

    fun printReceipt(sale: SaleData) {
        viewModelScope.launch {
            _printState.value = PrintState.Printing
            printingService.printSaleReceipt(...).onSuccess {
                _printState.value = PrintState.Success
            }.onFailure { e ->
                _printState.value = PrintState.Error(e.message ?: "Print failed")
            }
        }
    }
}

sealed interface PrintState {
    object Idle : PrintState
    object Connecting : PrintState
    data class Connected(val device: PrinterDevice) : PrintState
    object Printing : PrintState
    object Success : PrintState
    data class Error(val message: String) : PrintState
}
```

## Testing

```kotlin
// escpos/EscPosBuilderTest.kt
class EscPosBuilderTest {
    @Test
    fun `generates correct init command`() {
        val bytes = EscPosBuilder().init().build()
        assertArrayEquals(byteArrayOf(0x1B, 0x40), bytes)
    }

    @Test
    fun `generates correct text with alignment`() {
        val bytes = EscPosBuilder().alignCenter().textln("TEST").build()
        assertArrayEquals(byteArrayOf(0x1B, 0x61, 0x01, 0x54, 0x45, 0x53, 0x54, 0x0A), bytes)
    }

    @Test
    fun `generates correct barcode command`() {
        val bytes = EscPosBuilder().barcode("123456789", BarcodeType.CODE128).build()
        // GS h 162, GS w 2, GS H 2, GS k 73 9 "123456789"
        assertTrue(bytes.contentToString().contains("123456789"))
    }
}
```