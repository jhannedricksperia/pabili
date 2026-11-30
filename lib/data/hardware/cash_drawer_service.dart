import 'dart:async';
import 'package:flutter/services.dart';
import 'package:pabili/domain/value_objects/result.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'cash_drawer_service.g.dart';

@riverpod
CashDrawerService cashDrawerService(CashDrawerServiceRef ref) {
  return CashDrawerService();
}

class CashDrawerService {
  static const MethodChannel _channel = MethodChannel('pabili/cash_drawer');

  CashDrawerStatus _status = CashDrawerStatus.disconnected;
  String? _connectedDeviceAddress;
  final StreamController<CashDrawerStatus> _statusController = StreamController.broadcast();
  final StreamController<CashDrawerEvent> _eventController = StreamController.broadcast();

  CashDrawerStatus get status => _status;
  String? get connectedDeviceAddress => _connectedDeviceAddress;
  Stream<CashDrawerStatus> get statusStream => _statusController.stream;
  Stream<CashDrawerEvent> get eventStream => _eventController.stream;

  Future<Result<void>> initializeViaPrinter() async {
    try {
      _channel.setMethodCallHandler(_handleMethodCall);
      await _channel.invokeMethod('initializeViaPrinter');
      _status = CashDrawerStatus.connected;
      _connectedDeviceAddress = 'printer';
      _statusController.add(_status);
      return const Success(null);
    } on PlatformException catch (e) {
      return Failure(AppException.hardwareError('Failed to initialize cash drawer via printer: ${e.message}'));
    } catch (e, stackTrace) {
      return Failure(AppException.hardwareError('Failed to initialize cash drawer via printer', e, stackTrace));
    }
  }

  Future<Result<void>> initializeUsb(String deviceId) async {
    try {
      _channel.setMethodCallHandler(_handleMethodCall);
      final result = await _channel.invokeMethod('initializeUsb', {'deviceId': deviceId});
      if (result == true) {
        _status = CashDrawerStatus.connected;
        _connectedDeviceAddress = deviceId;
        _statusController.add(_status);
        return const Success(null);
      } else {
        return Failure(AppException.hardwareError('Failed to initialize USB cash drawer'));
      }
    } on PlatformException catch (e) {
      return Failure(AppException.hardwareError('Failed to initialize USB cash drawer: ${e.message}'));
    } catch (e, stackTrace) {
      return Failure(AppException.hardwareError('Failed to initialize USB cash drawer', e, stackTrace));
    }
  }

  Future<Result<void>> initializeBluetooth(String address) async {
    try {
      _channel.setMethodCallHandler(_handleMethodCall);
      final result = await _channel.invokeMethod('initializeBluetooth', {'address': address});
      if (result == true) {
        _status = CashDrawerStatus.connected;
        _connectedDeviceAddress = address;
        _statusController.add(_status);
        return const Success(null);
      } else {
        return Failure(AppException.hardwareError('Failed to initialize Bluetooth cash drawer'));
      }
    } on PlatformException catch (e) {
      return Failure(AppException.hardwareError('Failed to initialize Bluetooth cash drawer: ${e.message}'));
    } catch (e, stackTrace) {
      return Failure(AppException.hardwareError('Failed to initialize Bluetooth cash drawer', e, stackTrace));
    }
  }

  Future<Result<void>> open({int pin = 0, int duration = 200}) async {
    try {
      if (_status != CashDrawerStatus.connected) {
        return Failure(AppException.hardwareError('Cash drawer not connected'));
      }

      await _channel.invokeMethod('open', {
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

  Future<Result<CashDrawerStatusInfo>> getStatus() async {
    try {
      if (_status != CashDrawerStatus.connected) {
        return Success(CashDrawerStatusInfo(
          isConnected: false,
          isOpen: false,
          lastOpened: null,
        ));
      }

      final result = await _channel.invokeMethod('getStatus');
      return Success(CashDrawerStatusInfo.fromMap(result as Map<dynamic, dynamic>));
    } on PlatformException catch (e) {
      return Failure(AppException.hardwareError('Get cash drawer status failed: ${e.message}'));
    } catch (e, stackTrace) {
      return Failure(AppException.hardwareError('Get cash drawer status failed', e, stackTrace));
    }
  }

  Future<Result<void>> disconnect() async {
    try {
      await _channel.invokeMethod('disconnect');
      _connectedDeviceAddress = null;
      _status = CashDrawerStatus.disconnected;
      _statusController.add(_status);
      return const Success(null);
    } on PlatformException catch (e) {
      return Failure(AppException.hardwareError('Failed to disconnect cash drawer: ${e.message}'));
    } catch (e, stackTrace) {
      return Failure(AppException.hardwareError('Failed to disconnect cash drawer', e, stackTrace));
    }
  }

  void dispose() {
    _statusController.close();
    _eventController.close();
  }

  Future<void> _handleMethodCall(MethodCall call) async {
    switch (call.method) {
      case 'onStatusChanged':
        final status = CashDrawerStatus.values.byName(call.arguments['status'] as String);
        _status = status;
        _statusController.add(status);
        break;
      case 'onDrawerEvent':
        final event = CashDrawerEvent.fromMap(call.arguments as Map<dynamic, dynamic>);
        _eventController.add(event);
        break;
    }
  }
}

enum CashDrawerStatus { disconnected, connecting, connected, error }

class CashDrawerStatusInfo {
  final bool isConnected;
  final bool isOpen;
  final DateTime? lastOpened;
  final int? openCount;

  CashDrawerStatusInfo({
    required this.isConnected,
    required this.isOpen,
    this.lastOpened,
    this.openCount,
  });

  factory CashDrawerStatusInfo.fromMap(Map<dynamic, dynamic> map) {
    return CashDrawerStatusInfo(
      isConnected: map['isConnected'] as bool? ?? false,
      isOpen: map['isOpen'] as bool? ?? false,
      lastOpened: map['lastOpened'] != null ? DateTime.parse(map['lastOpened'] as String) : null,
      openCount: map['openCount'] as int?,
    );
  }
}

class CashDrawerEvent {
  final CashDrawerEventType type;
  final DateTime timestamp;
  final String? details;

  CashDrawerEvent({
    required this.type,
    required this.timestamp,
    this.details,
  });

  factory CashDrawerEvent.fromMap(Map<dynamic, dynamic> map) {
    return CashDrawerEvent(
      type: CashDrawerEventType.values.byName(map['type'] as String),
      timestamp: DateTime.parse(map['timestamp'] as String),
      details: map['details'] as String?,
    );
  }
}

enum CashDrawerEventType { opened, closed, error }