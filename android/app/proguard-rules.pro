# Flutter wrapper
-keep class io.flutter.app.** { *; }
-keep class io.flutter.plugin.** { *; }
-keep class io.flutter.util.** { *; }
-keep class io.flutter.view.** { *; }
-keep class io.flutter.** { *; }
-keep class io.flutter.plugins.** { *; }

# Supabase
-keep class io.supabase.** { *; }
-keep class com.supabase.** { *; }
-keep class postgresql.** { *; }

# Drift / SQLite
-keep class drift.** { *; }
-keep class sqlite3.** { *; }
-keep class android.database.sqlite.** { *; }

# Riverpod
-keep class flutter_riverpod.** { *; }
-keep class riverpod.** { *; }

# GoRouter
-keep class go_router.** { *; }

# Freezed / JSON Serialization
-keep class *.**.**.$* { *; }
-keep class *.**.**._* { *; }

# Dio
-keep class dio.** { *; }

# Bluetooth Serial
-keep class flutter_bluetooth_serial.** { *; }
-keep class com.ryanheise.just_audio.** { *; }

# USB Serial
-keep class usb_serial.** { *; }
-keep class com.hoho.android.usbserial.** { *; }

# Printing / ESC/POS
-keep class printing.** { *; }
-keep class esc_pos.** { *; }
-keep class pdf.** { *; }

# Mobile Scanner
-keep class mobile_scanner.** { *; }
-keep class com.google.mlkit.** { *; }

# WorkManager
-keep class androidx.work.** { *; }

# Firebase
-keep class com.google.firebase.** { *; }

# Keep annotations
-keepattributes *Annotation*
-keepattributes Signature
-keepattributes EnclosingMethod
-keepattributes InnerClasses

# Keep all enums
-keepclassmembers enum * {
    public static **[] values();
    public static ** valueOf(java.lang.String);
}

# Keep generated code
-keep class *.**Generated* { *; }
-keep class *.**Mapper* { *; }

# Optimize
-dontoptimize
-dontobfuscate