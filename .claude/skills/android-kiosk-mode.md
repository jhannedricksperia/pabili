---
name: android-kiosk-mode
description: Android kiosk/lockdown mode - device owner, task lock, kiosk launcher, system UI hiding, and remote management
---

# Android Kiosk Mode Skill

## Purpose
Complete kiosk/lockdown implementation for POS devices - device owner setup, task lock, system UI hiding, peripheral management, and remote device management.

## Kiosk Mode Types

### 1. App Pinning (Screen Pinning) - No Device Owner Required
```kotlin
// kiosk/ScreenPinning.kt
package com.pabili.pos.kiosk

import android.app.Activity
import android.app.admin.DevicePolicyManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.os.Build
import android.os.UserManager

class ScreenPinningManager(private val context: Context) {
    private val dpm = context.getSystemService(Context.DEVICE_POLICY_SERVICE) as DevicePolicyManager
    private val adminComponent = ComponentName(context, DeviceAdminReceiver::class.java)
    
    fun isScreenPinningSupported(): Boolean = 
        Build.VERSION.SDK_INT >= Build.VERSION_CODES.LOLLIPOP
    
    fun isDeviceOwner(): Boolean = 
        dpm.isDeviceOwnerApp(context.packageName)
    
    fun requestScreenPinning(activity: Activity): Boolean {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.LOLLIPOP) {
            if (dpm.isLockTaskPermitted(context.packageName)) {
                activity.startLockTask()
                return true
            } else {
                // Request permission
                val intent = Intent(DevicePolicyManager.ACTION_SET_LOCK_TASK_PACKAGES)
                intent.putExtra(DevicePolicyManager.EXTRA_LOCK_TASK_PACKAGES, arrayOf(context.packageName))
                activity.startActivityForResult(intent, 1001)
                return false
            }
        }
        return false
    }
    
    fun stopScreenPinning(activity: Activity) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.LOLLIPOP) {
            activity.stopLockTask()
        }
    }
    
    // For device owner: set lock task packages automatically
    fun setLockTaskPackages(packages: List<String>) {
        if (isDeviceOwner()) {
            dpm.setLockTaskPackages(adminComponent, packages.toTypedArray())
        }
    }
}
```

### 2. Device Owner (COBO/COPE) - Full Control
```xml
<!-- res/xml/device_admin_receiver.xml -->
<device-admin xmlns:android="http://schemas.android.com/apk/res/android">
    <uses-policies>
        <limit-password />
        <watch-login />
        <reset-password />
        <force-lock />
        <wipe-data />
        <expire-password />
        <encrypted-storage />
        <disable-camera />
        <disable-keyguard-features />
    </uses-policies>
</device-admin>
```

```kotlin
// kiosk/DeviceAdminReceiver.kt
package com.pabili.pos.kiosk

import android.app.admin.DeviceAdminReceiver
import android.content.Context
import android.content.Intent
import android.util.Log

class DeviceAdminReceiver : DeviceAdminReceiver() {
    override fun onEnabled(context: Context, intent: Intent) {
        super.onEnabled(context, intent)
        Log.d("Kiosk", "Device admin enabled")
        // Device owner activated
        KioskManager(context).onDeviceOwnerActivated()
    }
    
    override fun onDisabled(context: Context, intent: Intent) {
        super.onDisabled(context, intent)
        Log.d("Kiosk", "Device admin disabled")
    }
    
    override fun onLockTaskModeEntering(context: Context, intent: Intent, pkg: String) {
        super.onLockTaskModeEntering(context, intent, pkg)
        Log.d("Kiosk", "Lock task mode entering: $pkg")
    }
    
    override fun onLockTaskModeExiting(context: Context, intent: Intent) {
        super.onLockTaskModeExiting(context, intent)
        Log.d("Kiosk", "Lock task mode exiting")
    }
}
```

### 3. Dedicated Device (Kiosk Launcher) - Android 9+
```kotlin
// kiosk/KioskManager.kt
package com.pabili.pos.kiosk

import android.app.admin.DevicePolicyManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import android.os.UserManager
import android.provider.Settings
import androidx.core.app.ActivityCompat

class KioskManager(private val context: Context) {
    private val dpm = context.getSystemService(Context.DEVICE_POLICY_SERVICE) as DevicePolicyManager
    private val adminComponent = ComponentName(context, DeviceAdminReceiver::class.java)
    private val packageName = context.packageName
    
    fun isDeviceOwner(): Boolean = dpm.isDeviceOwnerApp(packageName)
    
    fun isKioskModeEnabled(): Boolean {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            return dpm.isDeviceOwnerApp(packageName) && 
                   dpm.getLockTaskPackages(adminComponent)?.contains(packageName) == true
        }
        return false
    }
    
    // Enable kiosk mode (requires device owner)
    fun enableKioskMode(): Result<Unit> = try {
        if (!isDeviceOwner()) {
            return Result.failure(IllegalStateException("Not device owner"))
        }
        
        // Set lock task packages
        dpm.setLockTaskPackages(adminComponent, arrayOf(packageName))
        
        // Disable status bar, navigation bar, etc.
        disableSystemUI()
        
        // Set as home launcher
        setAsHomeLauncher()
        
        // Configure user restrictions
        configureUserRestrictions()
        
        // Start lock task
        val activity = getCurrentActivity()
        activity?.startLockTask()
        
        Result.success(Unit)
    } catch (e: Exception) {
        Result.failure(e)
    }
    
    fun disableKioskMode(): Result<Unit> = try {
        if (!isDeviceOwner()) {
            return Result.failure(IllegalStateException("Not device owner"))
        }
        
        // Clear lock task packages
        dpm.setLockTaskPackages(adminComponent, null)
        
        // Re-enable system UI
        enableSystemUI()
        
        // Clear home launcher
        clearHomeLauncher()
        
        // Stop lock task
        getCurrentActivity()?.stopLockTask()
        
        Result.success(Unit)
    } catch (e: Exception) {
        Result.failure(e)
    }
    
    private fun disableSystemUI() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            // Device owner can hide system bars
            dpm.setStatusBarDisabled(adminComponent, true)
            dpm.setKeyguardDisabled(adminComponent, true)
        }
        
        // Restrict system settings
        val restrictions = dpm.getUserRestrictions(adminComponent)
        // Add restrictions via UserManager
    }
    
    private fun enableSystemUI() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            dpm.setStatusBarDisabled(adminComponent, false)
            dpm.setKeyguardDisabled(adminComponent, false)
        }
    }
    
    private fun configureUserRestrictions() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            val userManager = context.getSystemService(Context.USER_SERVICE) as UserManager
            
            // Common kiosk restrictions
            val restrictions = mapOf(
                UserManager.DISALLOW_SAFE_BOOT to true,
                UserManager.DISALLOW_FACTORY_RESET to true,
                UserManager.DISALLOW_ADD_USER to true,
                UserManager.DISALLOW_MOUNT_PHYSICAL_MEDIA to true,
                UserManager.DISALLOW_ADJUST_VOLUME to false, // Allow volume for POS
                UserManager.DISALLOW_USB_FILE_TRANSFER to true,
                UserManager.DISALLOW_DEBUGGING_FEATURES to true,
                UserManager.DISALLOW_INSTALL_UNKNOWN_SOURCES to true,
                UserManager.DISALLOW_UNINSTALL_APPS to true,
                UserManager.DISALLOW_SHARE_LOCATION to true,
                UserManager.DISALLOW_OUTGOING_CALLS to true,
                UserManager.DISALLOW_SMS to true,
                UserManager.DISALLOW_CONFIG_WIFI to true,
                UserManager.DISALLOW_CONFIG_BLUETOOTH to true,
                "no_boot_animation" to true,
            )
            
            restrictions.forEach { (key, value) ->
                try {
                    if (value is Boolean) {
                        userManager.setUserRestriction(key, value)
                    }
                } catch (e: Exception) {
                    // Some restrictions require device owner
                }
            }
        }
    }
    
    private fun setAsHomeLauncher() {
        val pm = context.packageManager
        val componentName = ComponentName(context, KioskLauncherActivity::class.java)
        
        pm.setComponentEnabledSetting(
            componentName,
            PackageManager.COMPONENT_ENABLED_STATE_ENABLED,
            PackageManager.DONT_KILL_APP
        )
        
        val intent = Intent(Intent.ACTION_MAIN).apply {
            addCategory(Intent.CATEGORY_HOME)
            addCategory(Intent.CATEGORY_DEFAULT)
            setComponent(componentName)
        }
        
        // Set as preferred home
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            dpm.addPersistentPreferredActivity(adminComponent, intent, 0)
        }
    }
    
    private fun clearHomeLauncher() {
        val pm = context.packageManager
        val componentName = ComponentName(context, KioskLauncherActivity::class.java)
        
        pm.setComponentEnabledSetting(
            componentName,
            PackageManager.COMPONENT_ENABLED_STATE_DEFAULT,
            PackageManager.DONT_KILL_APP
        )
        
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            dpm.clearPersistentPreferredActivities(adminComponent)
        }
    }
    
    fun onDeviceOwnerActivated() {
        // Called when device owner is activated
        // Configure device policies
        configureDevicePolicies()
    }
    
    private fun configureDevicePolicies() {
        // Password policy
        dpm.setPasswordQuality(adminComponent, DevicePolicyManager.PASSWORD_QUALITY_UNSPECIFIED)
        dpm.setPasswordMinimumLength(adminComponent, 0)
        
        // Disable camera if not needed
        // dpm.setCameraDisabled(adminComponent, true)
        
        // Network logging
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            dpm.setNetworkLoggingEnabled(adminComponent, true)
        }
        
        // Auto-time
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            dpm.setAutoTimeRequired(adminComponent, true)
            dpm.setAutoTimeZoneRequired(adminComponent, true)
        }
        
        // System update policy
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            dpm.setSystemUpdatePolicy(
                adminComponent,
                SystemUpdatePolicy.createWindowedInstallPolicy(60, 120) // 2-4 AM
            )
        }
        
        // Permissions grant
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            val permissions = arrayOf(
                android.Manifest.permission.CAMERA,
                android.Manifest.permission.ACCESS_FINE_LOCATION,
                android.Manifest.permission.BLUETOOTH_CONNECT,
                android.Manifest.permission.BLUETOOTH_SCAN,
            )
            dpm.setPermissionGrantState(adminComponent, packageName, permissions, 
                DevicePolicyManager.PERMISSION_GRANT_STATE_GRANTED)
        }
    }
    
    private fun getCurrentActivity(): android.app.Activity? {
        // Get current activity from your app's lifecycle
        return null // Implement based on your architecture
    }
}
```

## Kiosk Launcher Activity

```kotlin
// kiosk/KioskLauncherActivity.kt
package com.pabili.pos.kiosk

import android.content.Intent
import android.content.pm.PackageManager
import android.content.pm.ResolveInfo
import android.os.Build
import android.os.Bundle
import android.view.WindowManager
import androidx.appcompat.app.AppCompatActivity
import androidx.core.view.WindowCompat

class KioskLauncherActivity : AppCompatActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        
        // Hide system bars
        hideSystemUI()
        
        // Prevent screen off while in kiosk
        window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
        
        // Launch main POS activity
        launchPosApp()
        
        finish()
    }
    
    private fun hideSystemUI() {
        window.setDecorFitsSystemWindows(false)
        WindowCompat.setDecorFitsSystemWindows(window, false)
        
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            window.insetsController?.apply {
                hide(android.view.WindowInsets.Type.systemBars())
                systemBarsBehavior = android.view.WindowInsetsController.BEHAVIOR_SHOW_TRANSIENT_BARS_BY_SWIPE
            }
        } else {
            window.decorView.systemUiVisibility = (
                View.SYSTEM_UI_FLAG_IMMERSIVE_STICKY
                or View.SYSTEM_UI_FLAG_LAYOUT_STABLE
                or View.SYSTEM_UI_FLAG_LAYOUT_HIDE_NAVIGATION
                or View.SYSTEM_UI_FLAG_LAYOUT_FULLSCREEN
                or View.SYSTEM_UI_FLAG_HIDE_NAVIGATION
                or View.SYSTEM_UI_FLAG_FULLSCREEN
            )
        }
    }
    
    private fun launchPosApp() {
        val intent = packageManager.getLaunchIntentForPackage(packageName)
        if (intent != null) {
            intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TASK)
            startActivity(intent)
        }
    }
    
    override fun onWindowFocusChanged(hasFocus: Boolean) {
        super.onWindowFocusChanged(hasFocus)
        if (hasFocus) hideSystemUI()
    }
    
    override fun onBackPressed() {
        // Disable back button in kiosk mode
    }
}
```

## System UI Hiding (Immersive Mode)

```kotlin
// ui/SystemUiController.kt
package com.pabili.pos.ui

import android.app.Activity
import android.os.Build
import android.view.View
import android.view.Window
import android.view.WindowInsets
import android.view.WindowManager
import androidx.core.view.WindowCompat
import androidx.core.view.WindowInsetsControllerCompat

class SystemUiController(private val activity: Activity) {
    private val window = activity.window
    private val controller = WindowInsetsControllerCompat(window, window.decorView)
    
    fun hideSystemBars() {
        controller.hide(WindowInsets.Type.systemBars())
        controller.systemBarsBehavior = WindowInsetsControllerCompat.BEHAVIOR_SHOW_TRANSIENT_BARS_BY_SWIPE
    }
    
    fun showSystemBars() {
        controller.show(WindowInsets.Type.systemBars())
    }
    
    fun setImmersiveMode(enabled: Boolean) {
        if (enabled) {
            WindowCompat.setDecorFitsSystemWindows(window, false)
            window.setFlags(
                WindowManager.LayoutParams.FLAG_LAYOUT_NO_LIMITS,
                WindowManager.LayoutParams.FLAG_LAYOUT_NO_LIMITS
            )
            hideSystemBars()
        } else {
            WindowCompat.setDecorFitsSystemWindows(window, true)
            window.clearFlags(WindowManager.LayoutParams.FLAG_LAYOUT_NO_LIMITS)
            showSystemBars()
        }
    }
    
    // For legacy support
    @Suppress("DEPRECATION")
    fun legacyImmersiveMode(enabled: Boolean) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.R) {
            val decorView = window.decorView
            if (enabled) {
                decorView.systemUiVisibility = (
                    View.SYSTEM_UI_FLAG_IMMERSIVE_STICKY
                    or View.SYSTEM_UI_FLAG_LAYOUT_STABLE
                    or View.SYSTEM_UI_FLAG_LAYOUT_HIDE_NAVIGATION
                    or View.SYSTEM_UI_FLAG_LAYOUT_FULLSCREEN
                    or View.SYSTEM_UI_FLAG_HIDE_NAVIGATION
                    or View.SYSTEM_UI_FLAG_FULLSCREEN
                )
            } else {
                decorView.systemUiVisibility = View.SYSTEM_UI_FLAG_VISIBLE
            }
        }
    }
}
```

## Peripheral Management

```kotlin
// kiosk/PeripheralManager.kt
package com.pabili.pos.kiosk

import android.app.admin.DevicePolicyManager
import android.content.ComponentName
import android.content.Context
import android.hardware.usb.UsbManager
import android.os.Build

class PeripheralManager(private val context: Context) {
    private val dpm = context.getSystemService(Context.DEVICE_POLICY_SERVICE) as DevicePolicyManager
    private val adminComponent = ComponentName(context, DeviceAdminReceiver::class.java)
    private val usbManager = context.getSystemService(Context.USB_SERVICE) as UsbManager
    
    // USB device permission grant
    fun grantUsbPermission(deviceName: String, packageName: String = context.packageName) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q && isDeviceOwner()) {
            dpm.setPermissionGrantState(
                adminComponent,
                packageName,
                arrayOf("android.hardware.usb.action.USB_DEVICE_ATTACHED"),
                DevicePolicyManager.PERMISSION_GRANT_STATE_GRANTED
            )
        }
    }
    
    // Bluetooth permission
    fun grantBluetoothPermissions() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q && isDeviceOwner()) {
            val permissions = arrayOf(
                android.Manifest.permission.BLUETOOTH_CONNECT,
                android.Manifest.permission.BLUETOOTH_SCAN,
                android.Manifest.permission.BLUETOOTH_ADVERTISE,
            )
            dpm.setPermissionGrantState(adminComponent, context.packageName, permissions,
                DevicePolicyManager.PERMISSION_GRANT_STATE_GRANTED)
        }
    }
    
    // Auto-grant USB permissions for known devices
    fun setUsbDevicePermissionPolicy() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q && isDeviceOwner()) {
            // Grant permission for all USB devices (or specific VID/PID)
            // This requires device owner
        }
    }
    
    private fun isDeviceOwner(): Boolean = dpm.isDeviceOwnerApp(context.packageName)
}
```

## Remote Management (MDM Integration)

```kotlin
// kiosk/RemoteManagement.kt
package com.pabili.pos.kiosk

import android.app.admin.DevicePolicyManager
import android.content.ComponentName
import android.content.Context
import android.os.Build
import kotlinx.coroutines.*

class RemoteManagement(private val context: Context) {
    private val dpm = context.getSystemService(Context.DEVICE_POLICY_SERVICE) as DevicePolicyManager
    private val adminComponent = ComponentName(context, DeviceAdminReceiver::class.java)
    private val scope = CoroutineScope(Dispatchers.IO + SupervisorJob())
    
    // Factory reset protection
    fun setFactoryResetProtection(accounts: List<String>) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q && isDeviceOwner()) {
            dpm.setFactoryResetProtectionPolicy(adminComponent, accounts.toTypedArray())
        }
    }
    
    // Remote wipe
    fun wipeDevice(flags: Int = 0) {
        if (isDeviceOwner()) {
            dpm.wipeData(flags)
        }
    }
    
    // Lock device
    fun lockDevice() {
        dpm.lockNow()
    }
    
    // Set password
    fun setPassword(password: String, quality: Int = DevicePolicyManager.PASSWORD_QUALITY_ALPHANUMERIC) {
        if (isDeviceOwner()) {
            dpm.resetPassword(password, 0)
            dpm.setPasswordQuality(adminComponent, quality)
        }
    }
    
    // Install/uninstall apps silently
    fun installPackage(apkPath: String): Result<Unit> {
        if (isDeviceOwner()) {
            return try {
                dpm.installExistingPackage(adminComponent, apkPath)
                Result.success(Unit)
            } catch (e: Exception) {
                Result.failure(e)
            }
        }
        return Result.failure(IllegalStateException("Not device owner"))
    }
    
    fun uninstallPackage(packageName: String): Result<Unit> {
        if (isDeviceOwner()) {
            return try {
                dpm.uninstallPackage(adminComponent, packageName)
                Result.success(Unit)
            } catch (e: Exception) {
                Result.failure(e)
            }
        }
        return Result.failure(IllegalStateException("Not device owner"))
    }
    
    // Set app restrictions (managed configurations)
    fun setAppRestrictions(packageName: String, restrictions: Bundle) {
        if (isDeviceOwner()) {
            dpm.setApplicationRestrictions(adminComponent, packageName, restrictions)
        }
    }
    
    // Get device info for monitoring
    suspend fun getDeviceInfo(): DeviceInfo = withContext(Dispatchers.IO) {
        DeviceInfo(
            deviceId = Settings.Secure.getString(context.contentResolver, Settings.Secure.ANDROID_ID),
            serialNumber = Build.SERIAL,
            model = Build.MODEL,
            manufacturer = Build.MANUFACTURER,
            androidVersion = Build.VERSION.RELEASE,
            sdkVersion = Build.VERSION.SDK_INT,
            isDeviceOwner = isDeviceOwner(),
            batteryLevel = getBatteryLevel(),
            storageInfo = getStorageInfo(),
            networkInfo = getNetworkInfo(),
        )
    }
    
    private fun getBatteryLevel(): Int {
        // Use BatteryManager
        return 100
    }
    
    private fun getStorageInfo(): StorageInfo {
        val stats = android.os.StorageManager.from(context).getStorageVolumes()
        val total = stats.sumOf { it.totalBytes }
        val free = stats.sumOf { it.availableBytes }
        return StorageInfo(totalBytes = total, freeBytes = free)
    }
    
    private fun getNetworkInfo(): NetworkInfo {
        // Use ConnectivityManager
        return NetworkInfo(wifiConnected = true, ipAddress = "192.168.1.100")
    }
    
    private fun isDeviceOwner(): Boolean = dpm.isDeviceOwnerApp(context.packageName)
}

data class DeviceInfo(
    val deviceId: String?,
    val serialNumber: String,
    val model: String,
    val manufacturer: String,
    val androidVersion: String,
    val sdkVersion: Int,
    val isDeviceOwner: Boolean,
    val batteryLevel: Int,
    val storageInfo: StorageInfo,
    val networkInfo: NetworkInfo,
)

data class StorageInfo(val totalBytes: Long, val freeBytes: Long)
data class NetworkInfo(val wifiConnected: Boolean, val ipAddress: String)
```

## Provisioning Device Owner

### NFC Provisioning (bump)
```xml
<!-- res/xml/nfc_provisioning.xml -->
<nfc-provisioning xmlns:android="http://schemas.android.com/apk/res/android"
    android:package="com.pabili.pos"
    android:device-owner="com.pabili.pos.kiosk.DeviceAdminReceiver"
    android:device-owner-name="Pabili POS"
    android:device-owner-locale="en_US"
    android:wifi-ssid="POS-Network"
    android:wifi-security="WPA2"
    android:wifi-password="password123"
    android:locale="en_US"
    android:timezone="Asia/Manila" />
```

### QR Code Provisioning (Android 7+)
```json
{
  "android.app.extra.PROVISIONING_DEVICE_ADMIN_COMPONENT_NAME": "com.pabili.pos.kiosk.DeviceAdminReceiver",
  "android.app.extra.PROVISIONING_DEVICE_ADMIN_SIGNATURE_CHECKSUM": "SHA256_CHECKSUM",
  "android.app.extra.PROVISIONING_DEVICE_ADMIN_PACKAGE_DOWNLOAD_LOCATION": "https://example.com/app.apk",
  "android.app.extra.PROVISIONING_ADMIN_EXTRAS_BUNDLE": {
    "server_url": "https://mdm.pabili.com",
    "device_group": "pos-terminals"
  },
  "android.app.extra.PROVISIONING_LOCALE": "en_US",
  "android.app.extra.PROVISIONING_TIME_ZONE": "Asia/Manila",
  "android.app.extra.PROVISIONING_WIFI_SSID": "POS-Network",
  "android.app.extra.PROVISIONING_WIFI_SECURITY_TYPE": "WPA2",
  "android.app.extra.PROVISIONING_WIFI_PASSWORD": "password123",
  "android.app.extra.PROVISIONING_SKIP_ENCRYPTION": false
}
```

### ADB Provisioning (Testing)
```bash
# Set device owner via ADB (for testing only)
adb shell dpm set-device-owner com.pabili.pos/.kiosk.DeviceAdminReceiver

# Remove device owner
adb shell dpm remove-active-admin com.pabili.pos/.kiosk.DeviceAdminReceiver
```

## Manifest Configuration

```xml
<!-- AndroidManifest.xml -->
<application>
    <!-- Device Admin Receiver -->
    <receiver
        android:name=".kiosk.DeviceAdminReceiver"
        android:description="@string/device_admin_description"
        android:label="@string/device_admin_label"
        android:permission="android.permission.BIND_DEVICE_ADMIN"
        android:exported="true">
        <meta-data
            android:name="android.app.device_admin"
            android:resource="@xml/device_admin_receiver" />
        <intent-filter>
            <action android:name="android.app.action.DEVICE_ADMIN_ENABLED" />
            <action android:name="android.app.action.LOCK_TASK_ENTERING" />
            <action android:name="android.app.action.LOCK_TASK_EXITING" />
        </intent-filter>
    </receiver>
    
    <!-- Kiosk Launcher -->
    <activity
        android:name=".kiosk.KioskLauncherActivity"
        android:label="@string/app_name"
        android:theme="@style/Theme.Kiosk"
        android:exported="true"
        android:enabled="false"> <!-- Enabled programmatically -->
        <intent-filter>
            <action android:name="android.intent.action.MAIN" />
            <category android:name="android.intent.category.HOME" />
            <category android:name="android.intent.category.DEFAULT" />
        </intent-filter>
    </activity>
    
    <!-- Main POS Activity -->
    <activity
        android:name=".MainActivity"
        android:exported="true"
        android:launchMode="singleTask"
        android:lockTaskMode="if_whitelisted"
        android:theme="@style/Theme.POS.Fullscreen">
        <intent-filter>
            <action android:name="android.intent.action.MAIN" />
            <category android:name="android.intent.category.LAUNCHER" />
        </intent-filter>
    </activity>
</application>

<!-- Permissions -->
<uses-permission android:name="android.permission.MANAGE_DEVICE_ADMINS" />
<uses-permission android:name="android.permission.BIND_DEVICE_ADMIN" />
<uses-permission android:name="android.permission.INTERACT_ACROSS_USERS_FULL" />
```

## Testing

```kotlin
// kiosk/KioskManagerTest.kt
class KioskManagerTest {
    @Test
    fun `kiosk mode requires device owner`() {
        val context = ApplicationProvider.getApplicationContext<Context>()
        val manager = KioskManager(context)
        
        // Mock DevicePolicyManager
        // Verify enableKioskMode fails without device owner
    }
    
    @Test
    fun `peripheral manager grants USB permission`() {
        val context = ApplicationProvider.getApplicationContext<Context>()
        val manager = PeripheralManager(context)
        
        // Verify grantUsbPermission calls DPM correctly
    }
}
```