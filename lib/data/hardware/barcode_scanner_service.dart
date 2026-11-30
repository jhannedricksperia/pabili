import 'dart:async';
import 'package:flutter/services.dart';
import 'package:pabili/domain/value_objects/result.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'barcode_scanner_service.g.dart';

@riverpod
BarcodeScannerService barcodeScannerService(BarcodeScannerServiceRef ref) {
  return BarcodeScannerService();
}

class BarcodeScannerService {
  static const MethodChannel _channel = MethodChannel('pabili/barcode_scanner');

  ScannerConnectionStatus _status = ScannerConnectionStatus.disconnected;
  String? _connectedDeviceAddress;
  String? _connectedDeviceName;
  final StreamController<ScannerConnectionStatus> _statusController = StreamController.broadcast();
  final StreamController<BarcodeScanResult> _scanController = StreamController.broadcast();
  final StreamController<String> _rawDataController = StreamController.broadcast();

  ScannerConnectionStatus get status => _status;
  String? get connectedDeviceAddress => _connectedDeviceAddress;
  String? get connectedDeviceName => _connectedDeviceName;
  Stream<ScannerConnectionStatus> get statusStream => _statusController.stream;
  Stream<BarcodeScanResult> get scanStream => _scanController.stream;
  Stream<String> get rawDataStream => _rawDataController.stream;

  Future<Result<void>> initializeCameraScanner() async {
    try {
      _channel.setMethodCallHandler(_handleMethodCall);
      await _channel.invokeMethod('initializeCamera');
      _status = ScannerConnectionStatus.connected;
      _connectedDeviceName = 'Camera';
      _statusController.add(_status);
      return const Success(null);
    } on PlatformException catch (e) {
      return Failure(AppException.hardwareError('Failed to initialize camera scanner: ${e.message}'));
    } catch (e, stackTrace) {
      return Failure(AppException.hardwareError('Failed to initialize camera scanner', e, stackTrace));
    }
  }

  Future<Result<List<BluetoothScannerDevice>>> discoverBluetoothDevices() async {
    try {
      final result = await _channel.invokeMethod('discoverBluetoothDevices');
      final List<dynamic> devices = result as List<dynamic>;
      return Success(devices.map((d) => BluetoothScannerDevice.fromMap(d as Map<dynamic, dynamic>)).toList());
    } on PlatformException catch (e) {
      return Failure(AppException.hardwareError('Failed to discover Bluetooth scanners: ${e.message}'));
    } catch (e, stackTrace) {
      return Failure(AppException.hardwareError('Failed to discover Bluetooth scanners', e, stackTrace));
    }
  }

  Future<Result<void>> connectBluetooth(String address, {String? name}) async {
    try {
      _status = ScannerConnectionStatus.connecting;
      _statusController.add(_status);

      final result = await _channel.invokeMethod('connectBluetooth', {
        'address': address,
        'name': name,
      });

      if (result == true) {
        _connectedDeviceAddress = address;
        _connectedDeviceName = name;
        _status = ScannerConnectionStatus.connected;
        _statusController.add(_status);
        return const Success(null);
      } else {
        _status = ScannerConnectionStatus.disconnected;
        _statusController.add(_status);
        return Failure(AppException.hardwareError('Failed to connect to Bluetooth scanner'));
      }
    } on PlatformException catch (e) {
      _status = ScannerConnectionStatus.error;
      _statusController.add(_status);
      return Failure(AppException.hardwareError('Bluetooth scanner connection error: ${e.message}'));
    } catch (e, stackTrace) {
      _status = ScannerConnectionStatus.error;
      _statusController.add(_status);
      return Failure(AppException.hardwareError('Failed to connect to Bluetooth scanner', e, stackTrace));
    }
  }

  Future<Result<List<UsbScannerDevice>>> discoverUsbDevices() async {
    try {
      final result = await _channel.invokeMethod('getUsbDeviceList');
      final List<dynamic> devices = result as List<dynamic>;
      return Success(devices.map((d) => UsbScannerDevice.fromMap(d as Map<dynamic, dynamic>)).toList());
    } on PlatformException catch (e) {
      return Failure(AppException.hardwareError('Failed to discover USB scanners: ${e.message}'));
    } catch (e, stackTrace) {
      return Failure(AppException.hardwareError('Failed to discover USB scanners', e, stackTrace));
    }
  }

  Future<Result<void>> connectUsb(String deviceId) async {
    try {
      _status = ScannerConnectionStatus.connecting;
      _statusController.add(_status);

      final result = await _channel.invokeMethod('connectUsb', {'deviceId': deviceId});

      if (result == true) {
        _connectedDeviceAddress = deviceId;
        _connectedDeviceName = 'USB Scanner';
        _status = ScannerConnectionStatus.connected;
        _statusController.add(_status);
        return const Success(null);
      } else {
        _status = ScannerConnectionStatus.disconnected;
        _statusController.add(_status);
        return Failure(AppException.hardwareError('Failed to connect to USB scanner'));
      }
    } on PlatformException catch (e) {
      _status = ScannerConnectionStatus.error;
      _statusController.add(_status);
      return Failure(AppException.hardwareError('USB scanner connection error: ${e.message}'));
    } catch (e, stackTrace) {
      _status = ScannerConnectionStatus.error;
      _statusController.add(_status);
      return Failure(AppException.hardwareError('Failed to connect to USB scanner', e, stackTrace));
    }
  }

  Future<Result<void>> disconnect() async {
    try {
      await _channel.invokeMethod('disconnect');
      _connectedDeviceAddress = null;
      _connectedDeviceName = null;
      _status = ScannerConnectionStatus.disconnected;
      _statusController.add(_status);
      return const Success(null);
    } on PlatformException catch (e) {
      return Failure(AppException.hardwareError('Failed to disconnect scanner: ${e.message}'));
    } catch (e, stackTrace) {
      return Failure(AppException.hardwareError('Failed to disconnect scanner', e, stackTrace));
    }
  }

  Future<Result<void>> startScanning() async {
    try {
      if (_status != ScannerConnectionStatus.connected) {
        return Failure(AppException.hardwareError('Scanner not connected'));
      }
      await _channel.invokeMethod('startScanning');
      return const Success(null);
    } on PlatformException catch (e) {
      return Failure(AppException.hardwareError('Start scanning failed: ${e.message}'));
    } catch (e, stackTrace) {
      return Failure(AppException.hardwareError('Start scanning failed', e, stackTrace));
    }
  }

  Future<Result<void>> stopScanning() async {
    try {
      await _channel.invokeMethod('stopScanning');
      return const Success(null);
    } on PlatformException catch (e) {
      return Failure(AppException.hardwareError('Stop scanning failed: ${e.message}'));
    } catch (e, stackTrace) {
      return Failure(AppException.hardwareError('Stop scanning failed', e, stackTrace));
    }
  }

  Future<Result<BarcodeScanResult>> scanOnce() async {
    try {
      if (_status != ScannerConnectionStatus.connected) {
        return Failure(AppException.hardwareError('Scanner not connected'));
      }
      final result = await _channel.invokeMethod('scanOnce');
      return Success(BarcodeScanResult.fromMap(result as Map<dynamic, dynamic>));
    } on PlatformException catch (e) {
      return Failure(AppException.hardwareError('Scan failed: ${e.message}'));
    } catch (e, stackTrace) {
      return Failure(AppException.hardwareError('Scan failed', e, stackTrace));
    }
  }

  void dispose() {
    _statusController.close();
    _scanController.close();
    _rawDataController.close();
  }

  Future<void> _handleMethodCall(MethodCall call) async {
    switch (call.method) {
      case 'onScanResult':
        final scanResult = BarcodeScanResult.fromMap(call.arguments as Map<dynamic, dynamic>);
        _scanController.add(scanResult);
        break;
      case 'onRawData':
        _rawDataController.add(call.arguments['data'] as String);
        break;
      case 'onStatusChanged':
        final status = ScannerConnectionStatus.values.byName(call.arguments['status'] as String);
        _status = status;
        _statusController.add(status);
        break;
      case 'onDeviceDiscovered':
        // Handle device discovery
        break;
    }
  }
}

class BarcodeScanResult {
  final String code;
  final BarcodeFormat format;
  final DateTime timestamp;
  final String? rawData;

  BarcodeScanResult({
    required this.code,
    required this.format,
    required this.timestamp,
    this.rawData,
  });

  factory BarcodeScanResult.fromMap(Map<dynamic, dynamic> map) {
    return BarcodeScanResult(
      code: map['code'] as String,
      format: BarcodeFormat.values.byName(map['format'] as String),
      timestamp: DateTime.parse(map['timestamp'] as String),
      rawData: map['rawData'] as String?,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'code': code,
      'format': format.name,
      'timestamp': timestamp.toIso8601String(),
      'rawData': rawData,
    };
  }
}

enum BarcodeFormat {
  unknown,
  ean13,
  ean8,
  upcA,
  upcE,
  code128,
  code39,
  code93,
  codabar,
  itf,
  qrCode,
  dataMatrix,
  pdf417,
  aztec,
}

enum ScannerConnectionStatus { disconnected, connecting, connected, error }

class BluetoothScannerDevice {
  final String address;
  final String name;
  final bool isPaired;

  BluetoothScannerDevice({
    required this.address,
    required this.name,
    required this.isPaired,
  });

  factory BluetoothScannerDevice.fromMap(Map<dynamic, dynamic> map) {
    return BluetoothScannerDevice(
      address: map['address'] as String,
      name: map['name'] as String,
      isPaired: map['isPaired'] as bool? ?? false,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'address': address,
      'name': name,
      'isPaired': isPaired,
    };
  }
}

class UsbScannerDevice {
  final String deviceId;
  final String deviceName;
  final int vendorId;
  final int productId;
  final String? manufacturerName;
  final String? productName;
  final String? serialNumber;

  UsbScannerDevice({
    required this.deviceId,
    required this.deviceName,
    required this.vendorId,
    required this.productId,
    this.manufacturerName,
    this.productName,
    this.serialNumber,
  });

  factory UsbScannerDevice.fromMap(Map<dynamic, dynamic> map) {
    return UsbScannerDevice(
      deviceId: map['deviceId'] as String,
      deviceName: map['deviceName'] as String,
      vendorId: map['vendorId'] as int,
      productId: map['productId'] as int,
      manufacturerName: map['manufacturerName'] as String?,
      productName: map['productName'] as String?,
      serialNumber: map['serialNumber'] as String?,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'deviceId': deviceId,
      'deviceName': deviceName,
      'vendorId': vendorId,
      'productId': productId,
      'manufacturerName': manufacturerName,
      'productName': productName,
      'serialNumber': serialNumber,
    };
  }
}

enum ScannerType { camera, bluetooth, usb }