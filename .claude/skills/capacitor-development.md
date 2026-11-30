---
name: capacitor-development
description: Capacitor.js patterns for cross-platform mobile apps - native plugins, iOS/Android config, app store deployment
---

# Capacitor Development Skill

## Purpose
Building cross-platform mobile apps with Capacitor - native bridge, platform configuration, and deployment.

## Project Setup

### Initialize Capacitor
```bash
# In existing web project (React/Vue/Svelte/Angular)
npm install @capacitor/core @capacitor/cli
npx cap init "MyApp" "com.example.myapp"

# Add platforms
npm install @capacitor/ios @capacitor/android
npx cap add ios
npx cap add android
```

### Project Structure
```
my-app/
├── src/                    # Web app source
├── capacitor.config.ts     # Capacitor config
├── ios/                    # Xcode project (generated)
│   └── App/
├── android/                # Android Studio project (generated)
│   └── app/
└── plugins/                # Custom native plugins (optional)
```

## Configuration

### capacitor.config.ts
```typescript
import { CapacitorConfig } from '@capacitor/cli';

const config: CapacitorConfig = {
  appId: 'com.pabili.pos',
  appName: 'Pabili POS',
  webDir: 'dist',           // Build output directory
  bundledWebRuntime: false, // Use system WebView
  
  server: {
    url: 'https://app.pabili.com', // Live reload in dev
    cleartext: true,               // Allow HTTP for local dev
  },
  
  ios: {
    contentInset: 'automatic',
    scrollEnabled: true,
    limitsNavBarToVisibleBounds: true,
    backgroundColor: '#ffffff',
  },
  
  android: {
    allowMixedContent: true,
    captureInput: true,
    webContentsDebuggingEnabled: false, // Disable in production
    backgroundColor: '#ffffff',
    overrideUserAgent: 'PabiliPOS/1.0',
    appendUserAgent: 'Capacitor',
    buildOptions: {
      keystorePath: 'release-key.keystore',
      keystorePassword: process.env.KEYSTORE_PASSWORD,
      keyAlias: 'key',
      keyPassword: process.env.KEY_PASSWORD,
    },
  },
  
  plugins: {
    SplashScreen: {
      launchShowDuration: 2000,
      launchAutoHide: true,
      backgroundColor: '#6750a4',
      androidScaleType: 'CENTER_CROP',
      showSpinner: false,
    },
    StatusBar: {
      style: 'dark',
      backgroundColor: '#6750a4',
    },
    Keyboard: {
      resize: 'body',
      style: 'dark',
      resizeOnFullScreen: true,
    },
    LocalNotifications: {
      smallIcon: 'ic_stat_icon',
      iconColor: '#6750a4',
    },
    PushNotifications: {
      presentationOptions: ['badge', 'sound', 'alert'],
    },
    CapacitorHttp: {
      enabled: true, // Use native HTTP for CORS/cookies
    },
  },
};

export default config;
```

## Native Plugins

### Using Official Plugins
```bash
# Camera
npm install @capacitor/camera
npx cap sync

# Geolocation
npm install @capacitor/geolocation

# Filesystem
npm install @capacitor/filesystem

# Haptics
npm install @capacitor/haptics

# Network
npm install @capacitor/network

# Share
npm install @capacitor/share
```

### Plugin Usage (React Example)
```typescript
// hooks/useCamera.ts
import { Camera, CameraResultType, CameraSource } from '@capacitor/camera';
import { useCallback, useState } from 'react';

export function useCamera() {
  const [photo, setPhoto] = useState<string | null>(null);
  
  const takePhoto = useCallback(async () => {
    const image = await Camera.getPhoto({
      quality: 90,
      allowEditing: true,
      resultType: CameraResultType.DataUrl,
      source: CameraSource.Camera,
    });
    
    setPhoto(image.dataUrl!);
    return image.dataUrl;
  }, []);
  
  const pickFromGallery = useCallback(async () => {
    const image = await Camera.getPhoto({
      quality: 90,
      allowEditing: true,
      resultType: CameraResultType.DataUrl,
      source: CameraSource.Photos,
    });
    
    setPhoto(image.dataUrl!);
    return image.dataUrl;
  }, []);
  
  return { photo, takePhoto, pickFromGallery };
}

// Usage in component
function ProfilePhoto() {
  const { photo, takePhoto, pickFromGallery } = useCamera();
  
  return (
    <div>
      {photo && <img src={photo} alt="Profile" />}
      <button onClick={takePhoto}>Take Photo</button>
      <button onClick={pickFromGallery}>Choose from Gallery</button>
    </div>
  );
}
```

### Filesystem (Persistent Storage)
```typescript
import { Filesystem, Directory, Encoding } from '@capacitor/filesystem';

class LocalStorage {
  private static readonly DB_FILE = 'app-data.json';
  
  static async save<T>(key: string, data: T): Promise<void> {
    const existing = await this.loadAll();
    existing[key] = data;
    await Filesystem.writeFile({
      path: this.DB_FILE,
      data: JSON.stringify(existing),
      directory: Directory.Data,
      encoding: Encoding.UTF8,
    });
  }
  
  static async load<T>(key: string): Promise<T | null> {
    const all = await this.loadAll();
    return all[key] ?? null;
  }
  
  private static async loadAll(): Promise<Record<string, any>> {
    try {
      const result = await Filesystem.readFile({
        path: this.DB_FILE,
        directory: Directory.Data,
        encoding: Encoding.UTF8,
      });
      return JSON.parse(result.data as string);
    } catch {
      return {};
    }
  }
}
```

## Custom Native Plugins

### iOS Plugin (Swift)
```swift
// ios/Plugins/BluetoothPrinter/BluetoothPrinterPlugin.swift
import Capacitor
import CoreBluetooth

@objc(BluetoothPrinterPlugin)
public class BluetoothPrinterPlugin: CAPBridgedPlugin {
    public let identifier = "BluetoothPrinterPlugin"
    public let jsName = "BluetoothPrinter"
    public let pluginMethods: [CAPPluginMethod] = [
        CAPPluginMethod(name: "scan", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "connect", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "print", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "disconnect", returnType: CAPPluginReturnPromise),
    ]
    
    private var centralManager: CBCentralManager!
    private var discoveredPeripherals: [CBPeripheral] = []
    private var connectedPeripheral: CBPeripheral?
    
    public override func load() {
        centralManager = CBCentralManager(delegate: self, queue: nil)
    }
    
    @objc func scan(_ call: CAPPluginCall) {
        guard centralManager.state == .poweredOn else {
            call.reject("Bluetooth not available")
            return
        }
        
        discoveredPeripherals.removeAll()
        centralManager.scanForPeripherals(withServices: nil, options: nil)
        
        // Timeout after 10s
        DispatchQueue.main.asyncAfter(deadline: .now() + 10) {
            self.centralManager.stopScan()
            let devices = self.discoveredPeripherals.map { [
                "id": $0.identifier.uuidString,
                "name": $0.name ?? "Unknown",
                "rssi": $0.rssi ?? 0
            ]}
            call.resolve(["devices": devices])
        }
    }
    
    @objc func connect(_ call: CAPPluginCall) {
        guard let id = call.getString("id"),
              let peripheral = discoveredPeripherals.first(where: { $0.identifier.uuidString == id }) else {
            call.reject("Device not found")
            return
        }
        
        connectedPeripheral = peripheral
        peripheral.delegate = self
        centralManager.connect(peripheral, options: nil)
        
        // Wait for connection
        DispatchQueue.main.asyncAfter(deadline: .now() + 5) {
            if peripheral.state == .connected {
                call.resolve(["connected": true])
            } else {
                call.reject("Connection timeout")
            }
        }
    }
    
    @objc func print(_ call: CAPPluginCall) {
        guard let data = call.getString("data"),
              let peripheral = connectedPeripheral,
              peripheral.state == .connected else {
            call.reject("Not connected")
            return
        }
        
        // ESC/POS commands
        let printData = Data(data.utf8)
        // Write to characteristic...
        call.resolve(["success": true])
    }
}

extension BluetoothPrinterPlugin: CBCentralManagerDelegate {
    public func centralManagerDidUpdateState(_ central: CBCentralManager) {}
    
    public func centralManager(_ central: CBCentralManager, 
                               didDiscover peripheral: CBPeripheral,
                               advertisementData: [String: Any],
                               rssi: NSNumber) {
        if !discoveredPeripherals.contains(where: { $0.identifier == peripheral.identifier }) {
            discoveredPeripherals.append(peripheral)
        }
    }
}

extension BluetoothPrinterPlugin: CBPeripheralDelegate {
    public func peripheral(_ peripheral: CBPeripheral, 
                           didWriteValueFor characteristic: CBCharacteristic,
                           error: Error?) {}
}
```

### Android Plugin (Kotlin)
```kotlin
// android/plugins/bluetooth-printer/src/main/java/com/pabili/BluetoothPrinterPlugin.kt
package com.pabili

import android.bluetooth.BluetoothAdapter
import android.bluetooth.BluetoothDevice
import android.bluetooth.BluetoothSocket
import com.getcapacitor.*

@CapacitorPlugin(name = "BluetoothPrinter")
class BluetoothPrinterPlugin : Plugin() {
    
    private var bluetoothAdapter: BluetoothAdapter? = null
    private var bluetoothSocket: BluetoothSocket? = null
    private var discoveredDevices: MutableList<BluetoothDevice> = mutableListOf()
    
    override fun load() {
        bluetoothAdapter = BluetoothAdapter.getDefaultAdapter()
    }
    
    @PluginMethod
    fun scan(call: PluginCall) {
        if (bluetoothAdapter == null || !bluetoothAdapter!!.isEnabled) {
            call.reject("Bluetooth not available")
            return
        }
        
        discoveredDevices.clear()
        
        val receiver = object : BroadcastReceiver() {
            override fun onReceive(context: Context?, intent: Intent?) {
                val action = intent?.action
                if (action == BluetoothDevice.ACTION_FOUND) {
                    val device = intent.getParcelableExtra<BluetoothDevice>(BluetoothDevice.EXTRA_DEVICE)
                    if (device != null && !discoveredDevices.contains(device)) {
                        discoveredDevices.add(device)
                    }
                } else if (action == BluetoothAdapter.ACTION_DISCOVERY_FINISHED) {
                    val devices = discoveredDevices.map { device ->
                        JSObject().apply {
                            put("id", device.address)
                            put("name", device.name ?: "Unknown")
                        }
                    }
                    call.resolve(JSObject().put("devices", devices))
                }
            }
        }
        
        val filter = IntentFilter().apply {
            addAction(BluetoothDevice.ACTION_FOUND)
            addAction(BluetoothAdapter.ACTION_DISCOVERY_FINISHED)
        }
        activity?.registerReceiver(receiver, filter)
        
        bluetoothAdapter!!.startDiscovery()
        
        // Timeout
        Handler(Looper.getMainLooper()).postDelayed({
            bluetoothAdapter!!.cancelDiscovery()
        }, 10000)
    }
    
    @PluginMethod
    fun connect(call: PluginCall) {
        val address = call.getString("address") ?: return call.reject("Address required")
        val device = bluetoothAdapter?.getRemoteDevice(address) ?: return call.reject("Device not found")
        
        CoroutineScope(Dispatchers.IO).launch {
            try {
                bluetoothSocket = device.createRfcommSocketToServiceRecord(UUID.fromString("00001101-0000-1000-8000-00805F9B34FB"))
                bluetoothSocket!!.connect()
                call.resolve(JSObject().put("connected", true))
            } catch (e: Exception) {
                call.reject("Connection failed: ${e.message}")
            }
        }
    }
    
    @PluginMethod
    fun print(call: PluginCall) {
        val data = call.getString("data") ?: return call.reject("Data required")
        
        if (bluetoothSocket == null || !bluetoothSocket!!.isConnected) {
            return call.reject("Not connected")
        }
        
        CoroutineScope(Dispatchers.IO).launch {
            try {
                val outputStream = bluetoothSocket!!.outputStream
                // ESC/POS commands
                outputStream.write(data.toByteArray())
                outputStream.flush()
                call.resolve(JSObject().put("success", true))
            } catch (e: Exception) {
                call.reject("Print failed: ${e.message}")
            }
        }
    }
}
```

### Plugin Registration
```typescript
// plugins/bluetooth-printer/index.ts
import { registerPlugin, CapacitorException } from '@capacitor/core';

export interface BluetoothPrinterPlugin {
  scan(): Promise<{ devices: { id: string; name: string; rssi: number }[] }>;
  connect(options: { id: string }): Promise<{ connected: boolean }>;
  print(options: { data: string }): Promise<{ success: boolean }>;
  disconnect(): Promise<void>;
}

const BluetoothPrinter = registerPlugin<BluetoothPrinterPlugin>('BluetoothPrinter');

export { BluetoothPrinter };
```

## Building & Syncing

### Commands
```bash
# Build web assets
npm run build

# Sync to native projects
npx cap sync

# Open in IDE
npx cap open ios
npx cap open android

# Run on device
npx cap run ios
npx cap run android
```

### Live Reload (Development)
```bash
# Terminal 1: Start dev server
npm run dev -- --host

# Terminal 2: Sync with live reload
npx cap sync ios --live-reload
npx cap run ios --live-reload
```

## iOS Configuration

### Info.plist Permissions
```xml
<!-- ios/App/App/Info.plist -->
<key>NSCameraUsageDescription</key>
<string>This app needs camera access to scan barcodes and take photos</string>
<key>NSPhotoLibraryUsageDescription</key>
<string>This app needs photo library access to select images</string>
<key>NSLocationWhenInUseUsageDescription</key>
<string>This app needs location for store finder</string>
<key>NSBluetoothAlwaysUsageDescription</key>
<string>This app needs Bluetooth for printer connectivity</string>
<key>NSBluetoothPeripheralUsageDescription</key>
<string>This app needs Bluetooth for printer connectivity</string>
<key>NSMicrophoneUsageDescription</key>
<string>This app needs microphone for voice input</string>
```

### Xcode Settings
```bash
# Disable bitcode (deprecated)
# Build Settings > Enable Bitcode = NO

# Minimum deployment target
# iOS 13.0+

# Signing
# Team: Your Apple Developer Team
# Bundle Identifier: com.pabili.pos
```

## Android Configuration

### AndroidManifest.xml Permissions
```xml
<!-- android/app/src/main/AndroidManifest.xml -->
<uses-permission android:name="android.permission.CAMERA" />
<uses-permission android:name="android.permission.ACCESS_FINE_LOCATION" />
<uses-permission android:name="android.permission.ACCESS_COARSE_LOCATION" />
<uses-permission android:name="android.permission.BLUETOOTH" />
<uses-permission android:name="android.permission.BLUETOOTH_ADMIN" />
<uses-permission android:name="android.permission.BLUETOOTH_CONNECT" />
<uses-permission android:name="android.permission.BLUETOOTH_SCAN" />
<uses-permission android:name="android.permission.WRITE_EXTERNAL_STORAGE" />
<uses-permission android:name="android.permission.READ_EXTERNAL_STORAGE" />
<uses-permission android:name="android.permission.INTERNET" />
<uses-permission android:name="android.permission.ACCESS_NETWORK_STATE" />
<uses-permission android:name="android.permission.VIBRATE" />
<uses-permission android:name="android.permission.WAKE_LOCK" />
<uses-permission android:name="android.permission.FOREGROUND_SERVICE" />

<queries>
    <intent>
        <action android:name="android.intent.action.PROCESS_TEXT" />
        <data android:mimeType="text/plain" />
    </intent>
</queries>
```

### build.gradle (Module)
```gradle
// android/app/build.gradle
android {
    compileSdkVersion 34
    defaultConfig {
        applicationId "com.pabili.pos"
        minSdkVersion 23
        targetSdkVersion 34
        versionCode 1
        versionName "1.0"
        testInstrumentationRunner "androidx.test.runner.AndroidJUnitRunner"
        
        // For large apps
        multiDexEnabled true
    }
    
    signingConfigs {
        release {
            storeFile file('release-key.keystore')
            storePassword System.getenv('KEYSTORE_PASSWORD')
            keyAlias 'key'
            keyPassword System.getenv('KEY_PASSWORD')
        }
    }
    
    buildTypes {
        release {
            signingConfig signingConfigs.release
            minifyEnabled true
            proguardFiles getDefaultProguardFile('proguard-android-optimize.txt'), 'proguard-rules.pro'
        }
    }
}

dependencies {
    implementation 'androidx.appcompat:appcompat:1.6.1'
    implementation 'androidx.core:core-ktx:1.12.0'
    implementation 'com.getcapacitor:android:6.0.0'
    implementation 'com.google.android.material:material:1.11.0'
}
```

## App Store Deployment

### iOS App Store
```bash
# 1. Build for release
npx cap build ios

# 2. Open in Xcode
npx cap open ios

# 3. In Xcode:
# Product > Archive
# Distribute App > App Store Connect
# Upload

# 4. App Store Connect:
# - App Information
# - Pricing & Availability
# - App Privacy (required)
# - Age Rating
# - Submit for Review
```

### Android Play Store
```bash
# 1. Build release bundle
cd android
./gradlew bundleRelease

# Output: android/app/build/outputs/bundle/release/app-release.aab

# 2. Play Console:
# - Create release
# - Upload .aab
# - Complete store listing
# - Content rating
# - Target audience
# - Data safety
# - Submit for review
```

## Testing

### Unit Tests (Web)
```bash
npm test
```

### E2E Tests (Capacitor + Playwright)
```typescript
// e2e/app.spec.ts
import { test, expect } from '@playwright/test';

test.use({
  viewport: { width: 390, height: 844 }, // iPhone 12
  userAgent: 'Mozilla/5.0 (iPhone; CPU iPhone OS 16_0 like Mac OS X)...',
});

test('app loads and navigates', async ({ page }) => {
  await page.goto('capacitor://localhost/');
  await expect(page.locator('ion-app')).toBeVisible();
  
  await page.click('ion-tab-button[tab="orders"]');
  await expect(page.locator('ion-page')).toContainText('Orders');
});
```

### Device Testing
```bash
# iOS Simulator
xcrun simctl list devices
npx cap run ios --target="iPhone 15"

# Android Emulator
emulator -list-avds
npx cap run android --target="pixel_7"
```

## Troubleshooting

| Issue | Solution |
|-------|----------|
| White screen | Check `webDir` in config, run `npx cap sync` |
| Plugin not found | Run `npm install @capacitor/plugin-name && npx cap sync` |
| iOS build fails | Clean build folder (Cmd+Shift+K), update pods `cd ios && pod install` |
| Android build fails | `cd android && ./gradlew clean` |
| Live reload not working | Check `server.url` in config, ensure same network |
| Plugin permission denied | Add permissions to Info.plist / AndroidManifest.xml |