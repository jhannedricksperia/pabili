# PABILI POS - Flutter Android Point of Sale System

A production-ready, offline-first Point of Sale (POS) application built with Flutter for Android. Features multi-device sync, hardware integration (thermal printers, barcode scanners, cash drawers), and Supabase backend.

## 🚀 Features

### Core POS Features
- **Offline-First Architecture**: Full functionality without internet, syncs when online
- **Product Management**: Categories, variants, barcodes, stock tracking
- **Shopping Cart**: Add/remove items, quantity adjustments, discounts
- **Checkout**: Multiple payment methods (Cash, Card, GCash, Maya, Store Credit)
- **Receipt Printing**: ESC/POS thermal printing via Bluetooth, USB, or Network
- **Barcode Scanning**: Camera (ML Kit), Bluetooth HID, USB scanner support
- **Cash Drawer**: Auto-open via printer or direct connection

### Business Management
- **Customer Management**: Profiles, loyalty points, store credit
- **Inventory Tracking**: Stock movements, adjustments, low-stock alerts, reorder reports
- **Sales Reports**: Daily/weekly/monthly summaries, top products, payment breakdowns
- **Shift Management**: Open/close shifts, cash counting, register assignment
- **User Roles**: Admin, Manager, Cashier with PIN/biometric auth

### Technical Features
- **Multi-Device Sync**: Real-time Supabase Realtime + background sync queue
- **Conflict Resolution**: Last-write-wins, merge strategies, manual resolution
- **Clean Architecture**: Feature-first, Repository pattern, Riverpod state management
- **Type Safety**: Drift (SQLite), Freezed, JSON Serializable
- **Material 3 Design**: Custom design system with themes, components

## 🛠 Tech Stack

| Layer | Technology |
|-------|------------|
| Framework | Flutter 3.x / Dart 3.x |
| State Management | Riverpod 2.x (code generation) |
| Local Database | Drift (SQLite) |
| Backend | Supabase (PostgreSQL, Auth, Realtime, Storage) |
| Navigation | go_router |
| DI | Riverpod Providers |
| Serialization | Freezed + json_serializable |
| Hardware | ESC/POS, Bluetooth, USB, Camera (ML Kit) |
| Background Tasks | WorkManager |
| Logging | Custom structured logger |

## 📋 Prerequisites

- Flutter SDK 3.16+
- Dart SDK 3.2+
- Android Studio / VS Code
- Android device/emulator (API 24+)
- Supabase account

## 🚀 Quick Start

### 1. Clone and Setup

```bash
cd pabili
flutter pub get
```

### 2. Configure Supabase

Edit `lib/core/constants/app_constants.dart`:

```dart
static const String supabaseUrl = 'YOUR_SUPABASE_URL';
static const String supabaseAnonKey = 'YOUR_SUPABASE_ANON_KEY';
```

### 3. Run Database Migrations

In Supabase SQL Editor, run the migration files from `supabase/migrations/` (or use Supabase CLI).

### 4. Generate Code

```bash
# Linux/Mac
./scripts/build_runner.sh

# Windows
scripts\build_runner.bat

# Or manually
flutter pub run build_runner build --delete-conflicting-outputs
```

### 5. Run the App

```bash
flutter run
```

## 📁 Project Structure

```
lib/
├── core/                    # Core utilities
│   ├── constants/          # App constants, config
│   ├── logging/            # Structured logging
│   ├── network/            # Connectivity monitoring
│   └── errors/             # Exception hierarchy
├── data/                   # Data layer
│   ├── local/              # Local database (Drift)
│   │   ├── database/       # AppDatabase, tables, migrations
│   │   ├── dao/            # Data Access Objects
│   │   └── prefs/          # SharedPreferences wrapper
│   ├── remote/             # Supabase service
│   ├── repositories/       # Repository implementations
│   ├── sync/               # Sync service, queue
│   └── hardware/           # Hardware services
├── domain/                 # Domain layer
│   ├── entities/           # Freezed models
│   ├── repositories/       # Repository interfaces
│   └── value_objects/      # Result, Pagination, etc.
├── presentation/           # Presentation layer
│   ├── design_system/      # Material 3 design system
│   │   ├── tokens/         # Design tokens
│   │   ├── themes/         # Light/dark themes
│   │   └── components/     # Reusable UI components
│   ├── features/           # Feature screens
│   │   ├── auth/           # Login, PIN
│   │   ├── cart/           # Shopping cart
│   │   ├── checkout/       # Payment flow
│   │   ├── products/       # Product catalog
│   │   ├── inventory/      # Stock management
│   │   ├── customers/      # Customer management
│   │   ├── reports/        # Sales reports
│   │   ├── settings/       # App settings
│   │   └── hardware/       # Hardware config
│   ├── shared/             # Shared UI components
│   └── routes/             # GoRouter configuration
└── di/                     # Dependency injection
```

## 🔧 Hardware Setup

### Thermal Printer (ESC/POS)

**Bluetooth:**
1. Pair printer in Android Bluetooth settings
2. In app: Settings → Hardware → Thermal Printer → Bluetooth
3. Select paired device

**USB:**
1. Connect via USB OTG
2. Grant USB permission when prompted
3. In app: Settings → Hardware → Thermal Printer → USB

**Network:**
1. Connect printer to same WiFi
2. In app: Settings → Hardware → Thermal Printer → Network
3. Enter IP address and port (default 9100)

### Barcode Scanner

**Camera (ML Kit):**
- Works out of the box, no setup needed

**Bluetooth HID:**
1. Pair scanner in Android Bluetooth settings
2. In app: Settings → Hardware → Barcode Scanner → Bluetooth
3. Select paired device

**USB:**
1. Connect via USB OTG
2. Grant USB permission
3. In app: Settings → Hardware → Barcode Scanner → USB

### Cash Drawer

**Via Printer (RJ11/12):**
- Connect drawer to printer's cash drawer port
- Configure pin in Settings → Hardware → Thermal Printer
- Opens automatically on cash payment

**Direct USB/Bluetooth:**
- Configure in Settings → Hardware → Cash Drawer

## 📱 Build for Release

### Generate Keystore

```bash
keytool -genkey -v -keystore upload-keystore.jks -keyalg RSA -keysize 2048 -validity 10000 -alias upload
```

### Configure Signing

Create `android/key.properties`:

```properties
storePassword=your_store_password
keyPassword=your_key_password
keyAlias=upload
storeFile=../upload-keystore.jks
```

### Build APK/AAB

```bash
# APK
flutter build apk --release

# App Bundle (for Play Store)
flutter build appbundle --release
```

## 🧪 Testing

```bash
# Unit tests
flutter test

# Integration tests
flutter test integration_test/

# Coverage
flutter test --coverage
genhtml coverage/lcov.info -o coverage/html
```

## 📦 CI/CD

GitHub Actions workflow included at `.github/workflows/ci.yml`:
- Code generation verification
- Static analysis
- Unit/Widget tests
- Build APK/AAB
- Upload artifacts

## 🔐 Security

- PINs hashed locally (use bcrypt in production)
- Biometric authentication via `local_auth`
- Secure storage for tokens via `flutter_secure_storage`
- Network security config for cleartext traffic (dev only)
- ProGuard/R8 rules for release builds

## 📄 License

MIT License - see LICENSE file for details.

## 🤝 Contributing

1. Fork the repository
2. Create feature branch
3. Commit changes
4. Push to branch
5. Open Pull Request

## 📞 Support

For issues and feature requests, please use GitHub Issues.