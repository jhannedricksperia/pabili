import 'dart:async';
import 'dart:typed_data';
import 'package:flutter/services.dart';
import 'package:pabili/data/hardware/printer_service.dart';
import 'package:pabili/domain/value_objects/result.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'usb_printer_service.g.dart';

@riverpod
UsbPrinterService usbPrinterService(UsbPrinterServiceRef ref) {
  return UsbPrinterService();
}

class UsbPrinterService implements PrinterService {
  static const MethodChannel _channel = MethodChannel('pabili/usb_printer');

  PrinterConnectionStatus _status = PrinterConnectionStatus.disconnected;
  UsbPrinterDevice? _connectedDevice;
  final StreamController<PrinterConnectionStatus> _statusController = StreamController.broadcast();
  final StreamController<String> _dataController = StreamController.broadcast();

  @override
  PrinterConnectionStatus get status => _status;

  @override
  String? get connectedDeviceAddress => _connectedDevice?.deviceId;

  @override
  String? get connectedDeviceName => _connectedDevice?.productName;

  @override
  Stream<PrinterConnectionStatus> get statusStream => _statusController.stream;

  @override
  Stream<String> get dataStream => _dataController.stream;

  @override
  Future<Result<List<UsbPrinterDevice>>> discoverDevices() async {
    try {
      final result = await _channel.invokeMethod('getDeviceList');
      final List<dynamic> devices = result as List<dynamic>;
      return Success(devices.map((d) => UsbPrinterDevice.fromMap(d as Map<dynamic, dynamic>)).toList());
    } on PlatformException catch (e) {
      return Failure(AppException.hardwareError('Failed to discover USB devices: ${e.message}'));
    } catch (e, stackTrace) {
      return Failure(AppException.hardwareError('Failed to discover USB devices', e, stackTrace));
    }
  }

  @override
  Future<Result<void>> connect(String address, {String? name}) async {
    try {
      _updateStatus(PrinterConnectionStatus.connecting);

      // Find the device by address
      final devicesResult = await discoverDevices();
      if (devicesResult.isFailure) return devicesResult.map((_) => null);

      final device = devicesResult.value!.firstWhere(
        (d) => d.deviceId == address,
        orElse: () => throw Exception('Device not found'),
      );

      final result = await _channel.invokeMethod('connect', {
        'deviceId': device.deviceId,
        'vendorId': device.vendorId,
        'productId': device.productId,
      });

      if (result == true) {
        _connectedDevice = device;
        _updateStatus(PrinterConnectionStatus.connected);
        return const Success(null);
      } else {
        _updateStatus(PrinterConnectionStatus.disconnected);
        return Failure(AppException.hardwareError('Failed to connect to USB printer'));
      }
    } on PlatformException catch (e) {
      _updateStatus(PrinterConnectionStatus.error);
      return Failure(AppException.hardwareError('USB connection error: ${e.message}'));
    } catch (e, stackTrace) {
      _updateStatus(PrinterConnectionStatus.error);
      return Failure(AppException.hardwareError('Failed to connect to USB printer', e, stackTrace));
    }
  }

  @override
  Future<Result<void>> disconnect() async {
    try {
      await _channel.invokeMethod('disconnect');
      _connectedDevice = null;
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
      case 'onDeviceAttached':
        // Handle device attachment
        break;
      case 'onDeviceDetached':
        // Handle device detachment
        if (_connectedDevice?.deviceId == call.arguments['deviceId']) {
          _updateStatus(PrinterConnectionStatus.disconnected);
          _connectedDevice = null;
        }
        break;
    }
  }
}

class UsbPrinterDevice {
  final String deviceId;
  final String deviceName;
  final int vendorId;
  final int productId;
  final String? manufacturerName;
  final String? productName;
  final String? serialNumber;

  UsbPrinterDevice({
    required this.deviceId,
    required this.deviceName,
    required this.vendorId,
    required this.productId,
    this.manufacturerName,
    this.productName,
    this.serialNumber,
  });

  factory UsbPrinterDevice.fromMap(Map<dynamic, dynamic> map) {
    return UsbPrinterDevice(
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