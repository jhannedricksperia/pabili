package com.pabili.pos

import android.content.Intent
import android.hardware.usb.UsbManager
import android.os.Build
import android.os.Bundle
import android.provider.Settings
import androidx.annotation.NonNull
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugins.GeneratedPluginRegistrant

class MainActivity : FlutterActivity() {
    private val CHANNEL = "com.pabili.pos/hardware"
    private val USB_PERMISSION = "com.pabili.pos.USB_PERMISSION"

    override fun configureFlutterEngine(@NonNull flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        GeneratedPluginRegistrant.registerWith(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "requestUsbPermission" -> requestUsbPermission(call, result)
                "getUsbDevices" -> getUsbDevices(result)
                "openUsbDevice" -> openUsbDevice(call, result)
                "checkBluetoothPermissions" -> checkBluetoothPermissions(result)
                "requestBluetoothPermissions" -> requestBluetoothPermissions(result)
                "getDeviceInfo" -> getDeviceInfo(result)
                else -> result.notImplemented()
            }
        }
    }

    private fun requestUsbPermission(call: MethodCall, result: MethodChannel.Result) {
        val deviceName = call.argument<String>("deviceName")
        val usbManager = getSystemService(UsbManager::class.java)
        val device = usbManager.deviceList.values.firstOrNull { it.deviceName == deviceName }

        if (device != null) {
            val permissionIntent = Intent(USB_PERMISSION)
            usbManager.requestPermission(device, permissionIntent)
            result.success(true)
        } else {
            result.error("DEVICE_NOT_FOUND", "USB device not found", null)
        }
    }

    private fun getUsbDevices(result: MethodChannel.Result) {
        val usbManager = getSystemService(UsbManager::class.java)
        val devices = usbManager.deviceList.values.map { device ->
            mapOf(
                "deviceName" to device.deviceName,
                "vendorId" to device.vendorId,
                "productId" to device.productId,
                "deviceId" to device.deviceId
            )
        }
        result.success(devices)
    }

    private fun openUsbDevice(call: MethodCall, result: MethodChannel.Result) {
        // Handle USB device opening for esc_pos
        result.success(true)
    }

    private fun checkBluetoothPermissions(result: MethodChannel.Result) {
        val hasConnect = ContextCompat.checkSelfPermission(this, android.Manifest.permission.BLUETOOTH_CONNECT) == android.content.pm.PackageManager.PERMISSION_GRANTED
        val hasScan = ContextCompat.checkSelfPermission(this, android.Manifest.permission.BLUETOOTH_SCAN) == android.content.pm.PackageManager.PERMISSION_GRANTED
        val hasAdvertise = ContextCompat.checkSelfPermission(this, android.Manifest.permission.BLUETOOTH_ADVERTISE) == android.content.pm.PackageManager.PERMISSION_GRANTED

        result.success(mapOf(
            "connect" to hasConnect,
            "scan" to hasScan,
            "advertise" to hasAdvertise
        ))
    }

    private fun requestBluetoothPermissions(result: MethodChannel.Result) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            requestPermissions(
                arrayOf(
                    android.Manifest.permission.BLUETOOTH_CONNECT,
                    android.Manifest.permission.BLUETOOTH_SCAN,
                    android.Manifest.permission.BLUETOOTH_ADVERTISE
                ),
                1001
            ) { _, grantResults ->
                val allGranted = grantResults.all { it == android.content.pm.PackageManager.PERMISSION_GRANTED }
                result.success(allGranted)
            }
        } else {
            result.success(true)
        }
    }

    private fun getDeviceInfo(result: MethodChannel.Result) {
        result.success(mapOf(
            "model" to Build.MODEL,
            "manufacturer" to Build.MANUFACTURER,
            "androidVersion" to Build.VERSION.RELEASE,
            "sdkInt" to Build.VERSION.SDK_INT,
            "isTablet" to (resources.configuration.screenLayout and android.content.res.Configuration.SCREENLAYOUT_SIZE_MASK) >= android.content.res.Configuration.SCREENLAYOUT_SIZE_LARGE
        ))
    }
}