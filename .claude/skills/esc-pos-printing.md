---
name: esc-pos-printing
description: ESC/POS thermal printer integration - USB/Serial/Network printing, command reference, receipt templates, and driver patterns
---

# ESC/POS Printing Skill

## Purpose
Complete ESC/POS thermal printer integration for POS systems - USB, Serial, Network (TCP/IP) connections, command reference, receipt formatting, and cross-platform driver patterns.

## Connection Types

### USB Connection (Android)
```kotlin
// usb/UsbPrinterDriver.kt
package com.pabili.pos.usb

import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.hardware.usb.UsbConstants
import android.hardware.usb.UsbDevice
import android.hardware.usb.UsbDeviceConnection
import android.hardware.usb.UsbEndpoint
import android.hardware.usb.UsbInterface
import android.hardware.usb.UsbManager
import kotlinx.coroutines.*
import java.io.IOException

class UsbPrinterDriver(private val context: Context) {
    private val usbManager = context.getSystemService(Context.USB_SERVICE) as UsbManager
    private var connection: UsbDeviceConnection? = null
    private var device: UsbDevice? = null
    private var endpoint: UsbEndpoint? = null
    private val scope = CoroutineScope(Dispatchers.IO + SupervisorJob())

    // Common thermal printer VID/PID
    companion object {
        val KNOWN_PRINTERS = mapOf(
            // Star Micronics
            0x0483 to setOf(0x5740, 0x5741, 0x5742, 0x5743),
            // Epson
            0x04B8 to setOf(0x0202, 0x0E03, 0x0E04, 0x0E15, 0x0E1E),
            // Bixolon
            0x1343 to setOf(0x5001, 0x5002, 0x5003, 0x5004),
            // Citizen
            0x1504 to setOf(0x0001, 0x0002, 0x0003),
            // Generic/Common
            0x0416 to setOf(0x5011, 0x5012),
            0x0DD4 to setOf(0x0119),
        )
    }

    fun getAvailablePrinters(): List<UsbPrinterInfo> {
        val deviceList = usbManager.deviceList.values
        return deviceList
            .filter { isKnownPrinter(it) }
            .map { toPrinterInfo(it) }
            .toList()
    }

    private fun isKnownPrinter(device: UsbDevice): Boolean {
        return KNOWN_PRINTERS.entries.any { (vid, pids) ->
            device.vendorId == vid && pids.contains(device.productId)
        }
    }

    private fun toPrinterInfo(device: UsbDevice): UsbPrinterInfo = UsbPrinterInfo(
        deviceName = device.deviceName,
        vendorId = device.vendorId,
        productId = device.productId,
        manufacturerName = device.manufacturerName,
        productName = device.productName,
    )

    suspend fun connect(deviceName: String): Result<Unit> = suspendCancellableCoroutine { cont ->
        val device = usbManager.deviceList[deviceName] ?: return@suspendCancellableCoroutine 
            cont.resume(Result.failure(IllegalArgumentException("Device not found")))

        val permissionIntent = PendingIntent.getBroadcast(
            context, 0, Intent("USB_PERMISSION"), PendingIntent.FLAG_IMMUTABLE
        )

        val hasPermission = usbManager.hasPermission(device)
        if (!hasPermission) {
            usbManager.requestPermission(device, permissionIntent)
            // Wait for permission broadcast (simplified - use BroadcastReceiver in real impl)
        }

        scope.launch {
            val conn = usbManager.openDevice(device)
            if (conn == null) {
                cont.resume(Result.failure(IOException("Failed to open device")))
                return@launch
            }

            // Find bulk OUT endpoint
            var outEndpoint: UsbEndpoint? = null
            for (i in 0 until device.interfaceCount) {
                val intf = device.getInterface(i)
                for (e in 0 until intf.endpointCount) {
                    val ep = intf.getEndpoint(e)
                    if (ep.type == UsbConstants.USB_ENDPOINT_XFER_BULK && 
                        ep.direction == UsbConstants.USB_DIR_OUT) {
                        outEndpoint = ep
                        break
                    }
                }
                if (outEndpoint != null) break
            }

            outEndpoint ?: run {
                conn.close()
                cont.resume(Result.failure(IOException("No bulk OUT endpoint found")))
                return@launch
            }

            if (!conn.claimInterface(device.getInterface(0), true)) {
                conn.close()
                cont.resume(Result.failure(IOException("Failed to claim interface")))
                return@launch
            }

            this@UsbPrinterDriver.connection = conn
            this@UsbPrinterDriver.device = device
            this@UsbPrinterDriver.endpoint = outEndpoint
            cont.resume(Result.success(Unit))
        }
    }

    suspend fun print(data: ByteArray): Result<Unit> = try {
        val conn = connection ?: return Result.failure(IllegalStateException("Not connected"))
        val ep = endpoint ?: return Result.failure(IllegalStateException("No endpoint"))
        
        val transferred = conn.bulkTransfer(ep, data, data.size, 5000)
        if (transferred < 0) {
            Result.failure(IOException("Transfer failed"))
        } else {
            Result.success(Unit)
        }
    } catch (e: Exception) {
        Result.failure(e)
    }

    fun disconnect() {
        connection?.let { conn ->
            try { conn.releaseInterface(device?.getInterface(0)!!) } catch (_: Exception) {}
            try { conn.close() } catch (_: Exception) {}
        }
        connection = null
        device = null
        endpoint = null
    }

    fun isConnected(): Boolean = connection != null
}

data class UsbPrinterInfo(
    val deviceName: String,
    val vendorId: Int,
    val productId: Int,
    val manufacturerName: String?,
    val productName: String?,
)
```

### Serial/Bluetooth Classic (Android)
```kotlin
// serial/SerialPrinterDriver.kt
package com.pabili.pos.serial

import android.bluetooth.BluetoothAdapter
import android.bluetooth.BluetoothDevice
import android.bluetooth.BluetoothSocket
import kotlinx.coroutines.*
import java.io.IOException
import java.util.UUID

class SerialPrinterDriver {
    private var socket: BluetoothSocket? = null
    private var outputStream: java.io.OutputStream? = null
    private val scope = CoroutineScope(Dispatchers.IO + SupervisorJob())

    private val SPP_UUID = UUID.fromString("00001101-0000-1000-8000-00805F9B34FB")

    suspend fun connect(device: BluetoothDevice): Result<Unit> = try {
        socket = device.createRfcommSocketToServiceRecord(SPP_UUID)
        socket?.connect()
        outputStream = socket?.outputStream
        Result.success(Unit)
    } catch (e: Exception) {
        disconnect()
        Result.failure(e)
    }

    suspend fun print(data: ByteArray): Result<Unit> = try {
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

    fun isConnected(): Boolean = socket?.isConnected == true
}
```

### Network/TCP/IP (Ethernet/WiFi Printers)
```kotlin
// network/NetworkPrinterDriver.kt
package com.pabili.pos.network

import kotlinx.coroutines.*
import java.io.IOException
import java.net.InetSocketAddress
import java.net.Socket

class NetworkPrinterDriver(
    private val host: String,
    private val port: Int = 9100, // Default RAW port
    private val timeoutMs: Int = 5000,
) {
    private var socket: Socket? = null
    private var outputStream: java.io.OutputStream? = null
    private val scope = CoroutineScope(Dispatchers.IO + SupervisorJob())

    suspend fun connect(): Result<Unit> = try {
        socket = Socket()
        socket?.soTimeout = timeoutMs
        socket?.connect(InetSocketAddress(host, port), timeoutMs)
        outputStream = socket?.getOutputStream()
        Result.success(Unit)
    } catch (e: Exception) {
        disconnect()
        Result.failure(e)
    }

    suspend fun print(data: ByteArray): Result<Unit> = try {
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

    fun isConnected(): Boolean = socket?.isConnected == true && !socket?.isClosed == true
}

// Network printer discovery (mDNS/Bonjour)
class NetworkPrinterDiscovery {
    suspend fun discover(timeoutMs: Int = 5000): Result<List<NetworkPrinterInfo>> {
        // Use NsdManager for mDNS discovery
        // Or simple port scan for known printer ports (9100, 6101, 6102)
        return Result.success(emptyList()) // Placeholder
    }
}

data class NetworkPrinterInfo(
    val ipAddress: String,
    val port: Int,
    val name: String,
    val model: String?,
)
```

## Unified Printer Interface

```kotlin
// PrinterDriver.kt
package com.pabili.pos.printer

import kotlinx.coroutines.CoroutineScope

interface PrinterDriver {
    suspend fun connect(): Result<Unit>
    suspend fun print(data: ByteArray): Result<Unit>
    fun disconnect()
    fun isConnected(): Boolean
    val info: PrinterInfo
}

data class PrinterInfo(
    val id: String,
    val name: String,
    val type: PrinterType,
    val vendor: String? = null,
    val model: String? = null,
)

enum class PrinterType {
    USB, BLUETOOTH, NETWORK, SERIAL
}

// Factory
class PrinterDriverFactory {
    fun createDriver(info: PrinterInfo, context: Context? = null): PrinterDriver = when (info.type) {
        PrinterType.USB -> UsbPrinterDriver(context!!).apply { /* configure */ }
        PrinterType.BLUETOOTH -> BluetoothPrinterDriver().apply { /* configure */ }
        PrinterType.NETWORK -> NetworkPrinterDriver(info.id, info.model?.toIntOrNull() ?: 9100)
        PrinterType.SERIAL -> SerialPrinterDriver().apply { /* configure */ }
    }
}
```

## ESC/POS Command Reference

### Complete Command Set
```kotlin
// escpos/EscPosCommands.kt
package com.pabili.pos.escpos

class EscPos {
    companion object {
        // ===== INITIALIZATION =====
        const val INIT = byteArrayOf(0x1B, 0x40)              // ESC @ - Initialize
        const val SELECT_PRINTER = byteArrayOf(0x1B, 0x3D, 0x01) // ESC = - Select printer
        
        // ===== PRINT MODE =====
        fun printMode(emphasized: Boolean = false, doubleHeight: Boolean = false, 
                      doubleWidth: Boolean = false, underline: Boolean = false): ByteArray {
            var mode = 0
            if (emphasized) mode = mode or 0x08
            if (doubleHeight) mode = mode or 0x10
            if (doubleWidth) mode = mode or 0x20
            if (underline) mode = mode or 0x80
            return byteArrayOf(0x1B, 0x21, mode.toByte()) // ESC !
        }
        
        fun fontSize(width: Int, height: Int): ByteArray {
            // width: 1-8, height: 1-8
            val n = ((width - 1) shl 4) or (height - 1)
            return byteArrayOf(0x1D, 0x21, n.toByte()) // GS !
        }

        // ===== TEXT FORMATTING =====
        fun bold(on: Boolean) = byteArrayOf(0x1B, 0x45, if (on) 1 else 0)        // ESC E
        fun underline(mode: Int) = byteArrayOf(0x1B, 0x2D, mode.toByte())        // ESC - (0=off, 1=on, 2=double)
        fun emphasize(on: Boolean) = byteArrayOf(0x1B, 0x47, if (on) 1 else 0)   // ESC G
        fun invert(on: Boolean) = byteArrayOf(0x1D, 0x42, if (on) 1 else 0)      // GS B
        fun rotate(degrees: Int) = byteArrayOf(0x1B, 0x56, (degrees / 90).toByte()) // ESC V (0, 90, 180, 270)
        
        // ===== ALIGNMENT =====
        const val ALIGN_LEFT = byteArrayOf(0x1B, 0x61, 0x00)   // ESC a 0
        const val ALIGN_CENTER = byteArrayOf(0x1B, 0x61, 0x01) // ESC a 1
        const val ALIGN_RIGHT = byteArrayOf(0x1B, 0x61, 0x02)  // ESC a 2
        
        // ===== LINE SPACING =====
        fun lineSpacing(dots: Int) = byteArrayOf(0x1B, 0x33, dots.toByte()) // ESC 3
        const val DEFAULT_LINE_SPACING = byteArrayOf(0x1B, 0x32)              // ESC 2
        
        // ===== TEXT OUTPUT =====
        fun text(str: String, charset: String = "UTF-8") = str.toByteArray(charset)
        fun textln(str: String, charset: String = "UTF-8") = (str + "\n").toByteArray(charset)
        fun feed(lines: Int) = byteArrayOf(0x1B, 0x64, lines.toByte())        // ESC d
        fun feedToMark() = byteArrayOf(0x1B, 0x4A)                            // ESC J
        
        // ===== BARCODES =====
        // GS k m n d1...dn (m=type, n=length)
        fun barcode(data: String, type: BarcodeType = BarcodeType.CODE128,
                    width: Int = 2, height: Int = 162, hri: HriPosition = HriPosition.BELOW,
                    charset: String = "UTF-8"): ByteArray {
            val baos = java.io.ByteArrayOutputStream()
            baos.write(0x1D) // GS
            baos.write(0x68) // h
            baos.write(height.toByte())
            baos.write(0x1D) // GS
            baos.write(0x77) // w
            baos.write(width.toByte())
            baos.write(0x1D) // GS
            baos.write(0x48) // H
            baos.write(hri.value)
            baos.write(0x1D) // GS
            baos.write(0x6B) // k
            baos.write(type.value)
            baos.write(data.length.toByte())
            baos.write(data.toByteArray(charset))
            return baos.toByteArray()
        }
        
        // ===== QR CODE =====
        // GS ( k - QR Code
        fun qrCode(data: String, model: Int = 2, size: Int = 3, 
                   ecc: QrErrorCorrection = QrErrorCorrection.M,
                   charset: String = "UTF-8"): ByteArray {
            val baos = java.io.ByteArrayOutputStream()
            val dataBytes = data.toByteArray(charset)
            val len = dataBytes.size + 3
            
            // Function 165: Set model
            baos.write(byteArrayOf(0x1D, 0x28, 0x6B, 0x04, 0x00, 0x31, 0x41, model.toByte(), 0x00))
            // Function 169: Set size
            baos.write(byteArrayOf(0x1D, 0x28, 0x6B, 0x03, 0x00, 0x31, 0x43, ecc.value))
            // Function 167: Set error correction
            baos.write(byteArrayOf(0x1D, 0x28, 0x6B, 0x03, 0x00, 0x31, 0x45, size.toByte()))
            // Function 172: Store data
            baos.write(byteArrayOf(0x1D, 0x28, 0x6B, (len & 0xFF).toByte(), (len ushr 8).toByte(), 0x31, 0x50, 0x30))
            baos.write(dataBytes)
            // Function 177: Print
            baos.write(byteArrayOf(0x1D, 0x28, 0x6B, 0x03, 0x00, 0x31, 0x51, 0x30))
            
            return baos.toByteArray()
        }
        
        // ===== CUTTER =====
        const val CUT_FULL = byteArrayOf(0x1D, 0x56, 0x00)  // GS V 0
        const val CUT_PARTIAL = byteArrayOf(0x1D, 0x56, 0x01) // GS V 1
        
        // ===== CASH DRAWER =====
        fun kickDrawer(pin: Int = 0, onTime: Int = 25, offTime: Int = 250) = 
            byteArrayOf(0x1B, 0x70, pin.toByte(), onTime.toByte(), offTime.toByte()) // ESC p
        
        // ===== BEEP =====
        fun beep(times: Int = 1, duration: Int = 50) = {
            val baos = java.io.ByteArrayOutputStream()
            repeat(times) {
                baos.write(0x1B) // ESC
                baos.write(0x42) // B
                baos.write(duration.toByte())
                baos.write(50) // delay
            }
            baos.toByteArray()
        }
        
        // ===== IMAGE (Raster) =====
        // GS v 0 - Raster bit image
        fun rasterImage(width: Int, height: Int, data: ByteArray): ByteArray {
            val bytesPerLine = (width + 7) / 8
            val baos = java.io.ByteArrayOutputStream()
            baos.write(byteArrayOf(0x1D, 0x76, 0x30, 0x00)) // GS v 0
            baos.write(bytesPerLine and 0xFF)
            baos.write(bytesPerLine ushr 8)
            baos.write(height and 0xFF)
            baos.write(height ushr 8)
            baos.write(data)
            return baos.toByteArray()
        }
        
        // ===== PAGE MODE (Advanced) =====
        const val PAGE_MODE_START = byteArrayOf(0x1B, 0x4C)      // ESC L
        const val PAGE_MODE_END = byteArrayOf(0x1B, 0x53)        // ESC S
        fun pageArea(x: Int, y: Int, width: Int, height: Int) = {
            val baos = java.io.ByteArrayOutputStream()
            baos.write(0x1B) // ESC
            baos.write(0x57) // W
            writeInt(baos, x)
            writeInt(baos, y)
            writeInt(baos, width)
            writeInt(baos, height)
            baos.toByteArray()
        }
    }
    
    private fun writeInt(baos: java.io.ByteArrayOutputStream, value: Int) {
        baos.write(value and 0xFF)
        baos.write(value ushr 8)
    }
}

enum class BarcodeType(val value: Int) {
    UPC_A(0x41), UPC_E(0x42), EAN13(0x43), EAN8(0x44),
    CODE39(0x45), ITF(0x46), CODABAR(0x47), CODE93(0x48),
    CODE128(0x49), CODE128_AUTO(0x50), GS1_128(0x51),
}

enum class HriPosition(val value: Int) { NONE(0), ABOVE(1), BELOW(2), BOTH(3) }
enum class QrErrorCorrection(val value: Int) { L(0x30), M(0x31), Q(0x32), H(0x33) }
```

## Receipt Templates

### Template Engine
```kotlin
// receipt/ReceiptTemplate.kt
package com.pabili.pos.receipt

import com.pabili.pos.escpos.EscPos
import com.pabili.pos.domain.model.*
import java.text.NumberFormat
import java.util.Locale

class ReceiptTemplate(
    private val paperWidth: PaperWidth = PaperWidth.MM_80,
    private val charset: String = "UTF-8",
) {
    private val currencyFormat = NumberFormat.getCurrencyInstance(Locale("en", "PH")).apply {
        currency = java.util.Currency.getInstance("PHP")
        minimumFractionDigits = 2
        maximumFractionDigits = 2
    }
    
    private val maxChars = when (paperWidth) {
        PaperWidth.MM_58 -> 32
        PaperWidth.MM_80 -> 48
    }

    enum class PaperWidth { MM_58, MM_80 }

    fun buildSaleReceipt(
        store: StoreInfo,
        sale: SaleData,
        config: ReceiptConfig = ReceiptConfig(),
    ): ByteArray {
        val baos = java.io.ByteArrayOutputStream()
        val e = EscPos
        
        // Initialize
        baos.write(e.INIT)
        baos.write(e.DEFAULT_LINE_SPACING)
        
        // Header
        buildHeader(baos, store, config)
        
        // Sale info
        buildSaleInfo(baos, sale)
        
        // Items
        buildItems(baos, sale.items)
        
        // Totals
        buildTotals(baos, sale.totals)
        
        // Payments
        buildPayments(baos, sale.payments)
        
        // Footer
        buildFooter(baos, store, config)
        
        // Cut
        if (config.cutPaper) baos.write(e.CUT_PARTIAL)
        
        return baos.toByteArray()
    }

    private fun buildHeader(baos: java.io.ByteArrayOutputStream, store: StoreInfo, config: ReceiptConfig) {
        val e = EscPos
        
        if (config.logo != null) {
            // Print logo (requires raster conversion)
            // baos.write(e.rasterImage(...))
        }
        
        baos.write(e.ALIGN_CENTER)
        baos.write(e.bold(true))
        baos.write(e.fontSize(2, 2))
        baos.write(e.textln(store.name))
        baos.write(e.bold(false))
        baos.write(e.fontSize(1, 1))
        baos.write(e.textln(store.address))
        baos.write(e.textln("Tel: ${store.phone}"))
        baos.write(e.textln("TIN: ${store.tin}"))
        baos.write(e.feed(1))
        baos.write(e.textln("=".repeat(maxChars)))
        baos.write(e.feed(1))
    }

    private fun buildSaleInfo(baos: java.io.ByteArrayOutputStream, sale: SaleData) {
        val e = EscPos
        baos.write(e.ALIGN_LEFT)
        baos.write(e.bold(true))
        baos.write(e.textln("SALES INVOICE"))
        baos.write(e.bold(false))
        baos.write(e.textln("Invoice #: ${sale.invoiceNumber}"))
        baos.write(e.textln("Date: ${formatDateTime(sale.dateTime)}"))
        baos.write(e.textln("Cashier: ${sale.cashierName}"))
        sale.customerName?.let { baos.write(e.textln("Customer: $it")) }
        sale.referenceNumber?.let { baos.write(e.textln("Ref: $it")) }
        baos.write(e.textln("-".repeat(maxChars)))
        baos.write(e.feed(1))
    }

    private fun buildItems(baos: java.io.ByteArrayOutputStream, items: List<SaleItem>) {
        val e = EscPos
        
        // Column header
        baos.write(e.bold(true))
        baos.write(e.textln(sprintf("%-${maxChars}s", "ITEM           QTY      AMOUNT")))
        baos.write(e.bold(false))
        baos.write(e.textln("-".repeat(maxChars)))
        
        items.forEach { item ->
            val name = truncate(item.name, maxChars - 16)
            val qtyStr = item.quantity.toString().padStart(4)
            val amtStr = currencyFormat.format(item.lineTotal).padStart(10)
            
            baos.write(e.textln("$name $qtyStr $amtStr"))
            
            if (item.discount > 0) {
                baos.write(e.textln("  Discount: ${currencyFormat.format(item.discount)}".padStart(maxChars)))
            }
            item.variantName?.let {
                baos.write(e.textln("  $it".padStart(maxChars)))
            }
            item.serialNumber?.let {
                baos.write(e.textln("  SN: $it".padStart(maxChars)))
            }
        }
        
        baos.write(e.textln("-".repeat(maxChars)))
        baos.write(e.feed(1))
    }

    private fun buildTotals(baos: java.io.ByteArrayOutputStream, totals: SaleTotals) {
        val e = EscPos
        baos.write(e.ALIGN_RIGHT)
        
        fun line(label: String, amount: Double) {
            baos.write(e.textln(sprintf("%-${maxChars - 12}s %12s", label, currencyFormat.format(amount))))
        }
        
        line("Subtotal:", totals.subtotal)
        if (totals.discount > 0) line("Less Discount:", -totals.discount)
        line("Net Sales:", totals.netSales)
        line("VAT (12%):", totals.vat)
        if (totals.vatExempt > 0) line("VAT Exempt:", totals.vatExempt)
        if (totals.serviceCharge > 0) line("Service Charge:", totals.serviceCharge)
        
        baos.write(e.bold(true))
        baos.write(e.fontSize(2, 2))
        line("TOTAL:", totals.grandTotal)
        baos.write(e.bold(false))
        baos.write(e.fontSize(1, 1))
        baos.write(e.feed(1))
        baos.write(e.ALIGN_LEFT)
    }

    private fun buildPayments(baos: java.io.ByteArrayOutputStream, payments: List<Payment>) {
        val e = EscPos
        baos.write(e.bold(true))
        baos.write(e.textln("PAYMENTS"))
        baos.write(e.bold(false))
        baos.write(e.textln("-".repeat(maxChars)))
        
        payments.forEach { p ->
            baos.write(e.textln(sprintf("%-${maxChars - 12}s %12s", p.type.label, currencyFormat.format(p.amount))))
            if (p.change > 0) {
                baos.write(e.textln(sprintf("%-${maxChars - 12}s %12s", "Change", currencyFormat.format(p.change))))
            }
            p.referenceNumber?.let { ref ->
                baos.write(e.textln(sprintf("%-${maxChars}s", "  Ref: $ref")))
            }
        }
        baos.write(e.feed(1))
    }

    private fun buildFooter(baos: java.io.ByteArrayOutputStream, store: StoreInfo, config: ReceiptConfig) {
        val e = EscPos
        baos.write(e.ALIGN_CENTER)
        baos.write(e.textln("=".repeat(maxChars)))
        
        config.thankYouMessage?.let { baos.write(e.textln(it)) }
        config.returnPolicy?.let { baos.write(e.textln(it)) }
        
        baos.write(e.textln("VAT Reg. No: ${store.tin}"))
        store.permitNo?.let { baos.write(e.textln("Permit No: $it")) }
        baos.write(e.textln("This serves as your official receipt"))
        
        if (config.includeQrCode) {
            baos.write(e.feed(1))
            // QR code with receipt verification URL
            val qrData = "https://verify.pabili.com/r/${sale.invoiceNumber}"
            baos.write(e.qrCode(qrData, size = 4))
        }
        
        baos.write(e.feed(2))
    }

    private fun formatDateTime(instant: java.time.Instant): String =
        java.time.format.DateTimeFormatter.ofPattern("MM/dd/yyyy hh:mm a")
            .withZone(java.time.ZoneId.systemDefault())
            .format(instant)

    private fun truncate(str: String, maxLen: Int): String =
        if (str.length <= maxLen) str else str.substring(0, maxLen)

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

data class SaleData(
    val invoiceNumber: String,
    val dateTime: java.time.Instant,
    val cashierName: String,
    val customerName: String? = null,
    val referenceNumber: String? = null,
    val items: List<SaleItem>,
    val totals: SaleTotals,
    val payments: List<Payment>,
)

data class SaleItem(
    val name: String,
    val variantName: String? = null,
    val quantity: Int,
    val unitPrice: Double,
    val lineTotal: Double,
    val discount: Double = 0.0,
    val serialNumber: String? = null,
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

data class Payment(
    val type: PaymentType,
    val amount: Double,
    val change: Double = 0.0,
    val referenceNumber: String? = null,
)

enum class PaymentType(val label: String) {
    CASH("Cash"), CARD("Card"), GCASH("GCash"), MAYA("Maya"),
    CREDIT("Credit"), OTHER("Other"),
}

data class ReceiptConfig(
    val logo: ByteArray? = null,
    val thankYouMessage: String? = "Thank you for shopping!",
    val returnPolicy: String? = "Returns within 7 days with receipt",
    val cutPaper: Boolean = true,
    val includeQrCode: Boolean = true,
)
```

## Cross-Platform Usage (Capacitor Plugin)

```typescript
// plugins/escpos-printer/src/index.ts
import { registerPlugin } from '@capacitor/core';

export interface EscPosPrinterPlugin {
  // Discovery
  getUsbDevices(): Promise<{ devices: UsbDeviceInfo[] }>;
  getBluetoothDevices(): Promise<{ devices: BluetoothDeviceInfo[] }>;
  getNetworkPrinters(): Promise<{ printers: NetworkPrinterInfo[] }>;
  
  // Connection
  connectUsb(options: { deviceName: string }): Promise<void>;
  connectBluetooth(options: { address: string }): Promise<void>;
  connectNetwork(options: { host: string; port?: number }): Promise<void>;
  disconnect(): Promise<void>;
  
  // Printing
  printRaw(options: { data: string }): Promise<void>; // Base64 encoded
  printReceipt(options: { receipt: ReceiptData }): Promise<void>;
  
  // Status
  getStatus(): Promise<{ connected: boolean; device?: PrinterInfo }>;
}

export interface UsbDeviceInfo {
  deviceName: string;
  vendorId: number;
  productId: number;
  manufacturerName?: string;
  productName?: string;
}

export interface BluetoothDeviceInfo {
  id: string;
  name: string;
  address: string;
  paired: boolean;
}

export interface NetworkPrinterInfo {
  ip: string;
  port: number;
  name: string;
  model?: string;
}

export interface PrinterInfo {
  type: 'usb' | 'bluetooth' | 'network';
  name: string;
  identifier: string;
}

export interface ReceiptData {
  store: StoreInfo;
  sale: SaleData;
  config?: ReceiptConfig;
}

const EscPosPrinter = registerPlugin<EscPosPrinterPlugin>('EscPosPrinter');

export { EscPosPrinter };
```

```kotlin
// Android plugin implementation
@CapacitorPlugin(name = "EscPosPrinter")
class EscPosPrinterPlugin : Plugin() {
    private var driver: PrinterDriver? = null
    private val factory = PrinterDriverFactory()
    
    @PluginMethod
    fun getUsbDevices(call: PluginCall) {
        val driver = UsbPrinterDriver(activity!!)
        val devices = driver.getAvailablePrinters().map { info ->
            JSObject().apply {
                put("deviceName", info.deviceName)
                put("vendorId", info.vendorId)
                put("productId", info.productId)
                put("manufacturerName", info.manufacturerName)
                put("productName", info.productName)
            }
        }
        call.resolve(JSObject().put("devices", devices))
    }
    
    @PluginMethod
    fun connectUsb(call: PluginCall) {
        val deviceName = call.getString("deviceName") ?: return call.reject("deviceName required")
        
        val driver = UsbPrinterDriver(activity!!)
        CoroutineScope(Dispatchers.IO).launch {
            driver.connect(deviceName).onSuccess {
                this@EscPosPrinterPlugin.driver = driver
                call.resolve()
            }.onFailure { e ->
                call.reject("Connection failed: ${e.message}")
            }
        }
    }
    
    @PluginMethod
    fun printRaw(call: PluginCall) {
        val data = call.getString("data") ?: return call.reject("data required")
        val bytes = android.util.Base64.decode(data, android.util.Base64.DEFAULT)
        
        driver?.let { d ->
            CoroutineScope(Dispatchers.IO).launch {
                d.print(bytes).onSuccess { call.resolve() }
                    .onFailure { e -> call.reject("Print failed: ${e.message}") }
            }
        } ?: call.reject("Not connected")
    }
    
    @PluginMethod
    fun printReceipt(call: PluginCall) {
        // Parse receipt data from JSON and generate ESC/POS
        // Use ReceiptTemplate from shared Kotlin module
    }
}
```

## Testing

```kotlin
// escpos/EscPosTest.kt
class EscPosTest {
    @Test
    fun `init command`() {
        assertArrayEquals(byteArrayOf(0x1B, 0x40), EscPos.INIT)
    }
    
    @Test
    fun `barcode command structure`() {
        val cmd = EscPos.barcode("123456", BarcodeType.CODE128)
        // GS h height, GS w width, GS H hri, GS k type len data
        assertEquals(0x1D, cmd[0])
        assertEquals(0x68, cmd[1])
        assertTrue(cmd.contentToString().contains("123456"))
    }
    
    @Test
    fun `qr code command structure`() {
        val cmd = EscPos.qrCode("test")
        // Multiple GS ( k sequences
        assertTrue(cmd.count { it == 0x1D } >= 4)
    }
}
```