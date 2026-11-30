import 'dart:async';
import 'dart:typed_data';
import 'package:flutter/services.dart';
import 'package:pabili/data/hardware/printer_service.dart';
import 'package:pabili/domain/value_objects/result.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'bluetooth_printer_service.g.dart';

@riverpod
BluetoothPrinterService bluetoothPrinterService(BluetoothPrinterServiceRef ref) {
  return BluetoothPrinterService();
}

class BluetoothPrinterService implements PrinterService {
  static const MethodChannel _channel = MethodChannel('pabili/bluetooth_printer');

  PrinterConnectionStatus _status = PrinterConnectionStatus.disconnected;
  String? _connectedDeviceAddress;
  String? _connectedDeviceName;
  final StreamController<PrinterConnectionStatus> _statusController = StreamController.broadcast();
  final StreamController<String> _dataController = StreamController.broadcast();

  @override
  PrinterConnectionStatus get status => _status;

  @override
  String? get connectedDeviceAddress => _connectedDeviceAddress;

  @override
  String? get connectedDeviceName => _connectedDeviceName;

  @override
  Stream<PrinterConnectionStatus> get statusStream => _statusController.stream;

  @override
  Stream<String> get dataStream => _dataController.stream;

  @override
  Future<Result<List<BluetoothPrinterDevice>>> discoverDevices() async {
    try {
      final result = await _channel.invokeMethod('discoverDevices');
      final List<dynamic> devices = result as List<dynamic>;
      return Success(devices.map((d) => BluetoothPrinterDevice.fromMap(d as Map<dynamic, dynamic>)).toList());
    } on PlatformException catch (e) {
      return Failure(AppException.hardwareError('Failed to discover Bluetooth devices: ${e.message}'));
    } catch (e, stackTrace) {
      return Failure(AppException.hardwareError('Failed to discover Bluetooth devices', e, stackTrace));
    }
  }

  @override
  Future<Result<void>> connect(String address, {String? name}) async {
    try {
      _updateStatus(PrinterConnectionStatus.connecting);

      final result = await _channel.invokeMethod('connect', {
        'address': address,
        'name': name,
      });

      if (result == true) {
        _connectedDeviceAddress = address;
        _connectedDeviceName = name;
        _updateStatus(PrinterConnectionStatus.connected);
        return const Success(null);
      } else {
        _updateStatus(PrinterConnectionStatus.disconnected);
        return Failure(AppException.hardwareError('Failed to connect to printer'));
      }
    } on PlatformException catch (e) {
      _updateStatus(PrinterConnectionStatus.error);
      return Failure(AppException.hardwareError('Bluetooth connection error: ${e.message}'));
    } catch (e, stackTrace) {
      _updateStatus(PrinterConnectionStatus.error);
      return Failure(AppException.hardwareError('Failed to connect to printer', e, stackTrace));
    }
  }

  @override
  Future<Result<void>> disconnect() async {
    try {
      await _channel.invokeMethod('disconnect');
      _connectedDeviceAddress = null;
      _connectedDeviceName = null;
      _updateStatus(PrinterConnectionStatus.disconnected);
      return const Success(null);
    } on PlatformException catch (e) {
      return Failure(AppException.hardwareError('Failed to disconnect: ${e.message}'));
    } catch (e, stackTrace) {
      return Failure(AppException.hardwareError('Failed to disconnect', e, stackTrace));
    }
  }

  @override
  Future<Result<void>> printBytes(Uint8List bytes) async {
    try {
      if (_status != PrinterConnectionStatus.connected) {
        return Failure(AppException.hardwareError('Printer not connected'));
      }

      await _channel.invokeMethod('printBytes', {'bytes': bytes});
      return const Success(null);
    } on PlatformException catch (e) {
      return Failure(AppException.hardwareError('Print failed: ${e.message}'));
    } catch (e, stackTrace) {
      return Failure(AppException.hardwareError('Print failed', e, stackTrace));
    }
  }

  @override
  Future<Result<void>> printText(String text, {bool bold = false, bool underline = false, int size = 0, int align = 0}) async {
    try {
      if (_status != PrinterConnectionStatus.connected) {
        return Failure(AppException.hardwareError('Printer not connected'));
      }

      await _channel.invokeMethod('printText', {
        'text': text,
        'bold': bold,
        'underline': underline,
        'size': size,
        'align': align,
      });
      return const Success(null);
    } on PlatformException catch (e) {
      return Failure(AppException.hardwareError('Print text failed: ${e.message}'));
    } catch (e, stackTrace) {
      return Failure(AppException.hardwareError('Print text failed', e, stackTrace));
    }
  }

  @override
  Future<Result<void>> feedPaper(int lines) async {
    try {
      if (_status != PrinterConnectionStatus.connected) {
        return Failure(AppException.hardwareError('Printer not connected'));
      }

      await _channel.invokeMethod('feedPaper', {'lines': lines});
      return const Success(null);
    } on PlatformException catch (e) {
      return Failure(AppException.hardwareError('Feed paper failed: ${e.message}'));
    } catch (e, stackTrace) {
      return Failure(AppException.hardwareError('Feed paper failed', e, stackTrace));
    }
  }

  @override
  Future<Result<void>> cutPaper({bool fullCut = true}) async {
    try {
      if (_status != PrinterConnectionStatus.connected) {
        return Failure(AppException.hardwareError('Printer not connected'));
      }

      await _channel.invokeMethod('cutPaper', {'fullCut': fullCut});
      return const Success(null);
    } on PlatformException catch (e) {
      return Failure(AppException.hardwareError('Cut paper failed: ${e.message}'));
    } catch (e, stackTrace) {
      return Failure(AppException.hardwareError('Cut paper failed', e, stackTrace));
    }
  }

  @override
  Future<Result<void>> openCashDrawer({int pin = 0, int duration = 200}) async {
    try {
      if (_status != PrinterConnectionStatus.connected) {
        return Failure(AppException.hardwareError('Printer not connected'));
      }

      await _channel.invokeMethod('openCashDrawer', {
        'pin': pin,
        'duration': duration,
      });
      return const Success(null);
    } on PlatformException catch (e) {
      return Failure(AppException.hardwareError('Open cash drawer failed: ${e.message}'));
    } catch (e, stackTrace) {
      return Failure(AppException.hardwareError('Open cash drawer failed', e, stackTrace));
    }
  }

  @override
  Future<Result<PrinterStatus>> getStatus() async {
    try {
      if (_status != PrinterConnectionStatus.connected) {
        return Success(PrinterStatus(
          isConnected: false,
          isOnline: false,
          hasPaper: false,
          isCoverOpen: false,
        ));
      }

      final result = await _channel.invokeMethod('getStatus');
      return Success(PrinterStatus.fromMap(result as Map<dynamic, dynamic>));
    } on PlatformException catch (e) {
      return Failure(AppException.hardwareError('Get status failed: ${e.message}'));
    } catch (e, stackTrace) {
      return Failure(AppException.hardwareError('Get status failed', e, stackTrace));
    }
  }

  @override
  Future<Result<void>> initialize() async {
    try {
      _channel.setMethodCallHandler(_handleMethodCall);
      await _channel.invokeMethod('initialize');
      return const Success(null);
    } on PlatformException catch (e) {
      return Failure(AppException.hardwareError('Initialize failed: ${e.message}'));
    } catch (e, stackTrace) {
      return Failure(AppException.hardwareError('Initialize failed', e, stackTrace));
    }
  }

  @override
  void dispose() {
    _statusController.close();
    _dataController.close();
  }

  void _updateStatus(PrinterConnectionStatus status) {
    _status = status;
    _statusController.add(status);
  }

  Future<void> _handleMethodCall(MethodCall call) async {
    switch (call.method) {
      case 'onStatusChanged':
        final status = PrinterConnectionStatus.values.byName(call.arguments['status'] as String);
        _updateStatus(status);
        break;
      case 'onDataReceived':
        _dataController.add(call.arguments['data'] as String);
        break;
      case 'onDeviceDiscovered':
        // Handle device discovery if needed
        break;
    }
  }
}

class BluetoothPrinterDevice {
  final String address;
  final String name;
  final bool isPaired;
  final int? deviceClass;

  BluetoothPrinterDevice({
    required this.address,
    required this.name,
    required this.isPaired,
    this.deviceClass,
  });

  factory BluetoothPrinterDevice.fromMap(Map<dynamic, dynamic> map) {
    return BluetoothPrinterDevice(
      address: map['address'] as String,
      name: map['name'] as String,
      isPaired: map['isPaired'] as bool? ?? false,
      deviceClass: map['deviceClass'] as int?,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'address': address,
      'name': name,
      'isPaired': isPaired,
      'deviceClass': deviceClass,
    };
  }
}

enum PrinterConnectionStatus { disconnected, connecting, connected, error }

class PrinterStatus {
  final bool isConnected;
  final bool isOnline;
  final bool hasPaper;
  final bool isCoverOpen;
  final int? batteryLevel;

  PrinterStatus({
    required this.isConnected,
    required this.isOnline,
    required this.hasPaper,
    required this.isCoverOpen,
    this.batteryLevel,
  });

  factory PrinterStatus.fromMap(Map<dynamic, dynamic> map) {
    return PrinterStatus(
      isConnected: map['isConnected'] as bool? ?? false,
      isOnline: map['isOnline'] as bool? ?? false,
      hasPaper: map['hasPaper'] as bool? ?? false,
      isCoverOpen: map['isCoverOpen'] as bool? ?? false,
      batteryLevel: map['batteryLevel'] as int?,
    );
  }
}