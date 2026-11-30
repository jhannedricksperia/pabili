import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:pabili/data/hardware/printer_service.dart';
import 'package:pabili/domain/value_objects/result.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'network_printer_service.g.dart';

@riverpod
NetworkPrinterService networkPrinterService(NetworkPrinterServiceRef ref) {
  return NetworkPrinterService();
}

class NetworkPrinterService implements PrinterService {
  PrinterConnectionStatus _status = PrinterConnectionStatus.disconnected;
  Socket? _socket;
  String? _host;
  int? _port;
  final StreamController<PrinterConnectionStatus> _statusController = StreamController.broadcast();
  final StreamController<String> _dataController = StreamController.broadcast();

  @override
  PrinterConnectionStatus get status => _status;

  @override
  String? get connectedDeviceAddress => _host != null ? '$_host:$_port' : null;

  @override
  String? get connectedDeviceName => _host;

  @override
  Stream<PrinterConnectionStatus> get statusStream => _statusController.stream;

  @override
  Stream<String> get dataStream => _dataController.stream;

  @override
  Future<Result<List<NetworkPrinterDevice>>> discoverDevices() async {
    // Network printers typically don't support discovery via broadcast
    // Return empty list - user needs to enter IP manually
    return const Success([]);
  }

  @override
  Future<Result<void>> connect(String address, {String? name}) async {
    try {
      _updateStatus(PrinterConnectionStatus.connecting);

      // Parse address (format: "ip:port" or just "ip")
      final parts = address.split(':');
      _host = parts[0];
      _port = parts.length > 1 ? int.parse(parts[1]) : 9100;

      _socket = await Socket.connect(_host!, _port!, timeout: const Duration(seconds: 10))
          .timeout(const Duration(seconds: 10));

      _socket!.setOption(SocketOption.tcpNoDelay, true);

      _updateStatus(PrinterConnectionStatus.connected);
      return const Success(null);
    } on SocketException catch (e) {
      _updateStatus(PrinterConnectionStatus.error);
      return Failure(AppException.hardwareError('Network connection error: ${e.message}'));
    } on TimeoutException {
      _updateStatus(PrinterConnectionStatus.error);
      return Failure(AppException.hardwareError('Connection timeout'));
    } catch (e, stackTrace) {
      _updateStatus(PrinterConnectionStatus.error);
      return Failure(AppException.hardwareError('Failed to connect to network printer', e, stackTrace));
    }
  }

  @override
  Future<Result<void>> disconnect() async {
    try {
      await _socket?.close();
      _socket = null;
      _host = null;
      _port = null;
      _updateStatus(PrinterConnectionStatus.disconnected);
      return const Success(null);
    } catch (e, stackTrace) {
      return Failure(AppException.hardwareError('Failed to disconnect', e, stackTrace));
    }
  }

  @override
  Future<Result<void>> printBytes(List<int> bytes) async {
    try {
      if (_status != PrinterConnectionStatus.connected || _socket == null) {
        return Failure(AppException.hardwareError('Printer not connected'));
      }

      _socket!.add(bytes);
      await _socket!.flush();
      return const Success(null);
    } catch (e, stackTrace) {
      return Failure(AppException.hardwareError('Print failed', e, stackTrace));
    }
  }

  @override
  Future<Result<void>> printText(String text, {bool bold = false, bool underline = false, int size = 0, int align = 0}) async {
    try {
      if (_status != PrinterConnectionStatus.connected || _socket == null) {
        return Failure(AppException.hardwareError('Printer not connected'));
      }

      final bytes = _encodeText(text, bold: bold, underline: underline, size: size, align: align);
      return await printBytes(bytes);
    } catch (e, stackTrace) {
      return Failure(AppException.hardwareError('Print text failed', e, stackTrace));
    }
  }

  @override
  Future<Result<void>> feedPaper(int lines) async {
    try {
      if (_status != PrinterConnectionStatus.connected || _socket == null) {
        return Failure(AppException.hardwareError('Printer not connected'));
      }

      // ESC/POS feed paper command
      final bytes = [0x1B, 0x64, lines]; // ESC d n
      return await printBytes(bytes);
    } catch (e, stackTrace) {
      return Failure(AppException.hardwareError('Feed paper failed', e, stackTrace));
    }
  }

  @override
  Future<Result<void>> cutPaper({bool fullCut = true}) async {
    try {
      if (_status != PrinterConnectionStatus.connected || _socket == null) {
        return Failure(AppException.hardwareError('Printer not connected'));
      }

      // ESC/POS cut paper command
      final bytes = fullCut
          ? [0x1D, 0x56, 0x00] // GS V m n (full cut)
          : [0x1D, 0x56, 0x01]; // GS V m n (partial cut)
      return await printBytes(bytes);
    } catch (e, stackTrace) {
      return Failure(AppException.hardwareError('Cut paper failed', e, stackTrace));
    }
  }

  @override
  Future<Result<void>> openCashDrawer({int pin = 0, int duration = 200}) async {
    try {
      if (_status != PrinterConnectionStatus.connected || _socket == null) {
        return Failure(AppException.hardwareError('Printer not connected'));
      }

      // ESC/POS cash drawer command
      // pin 0 = drawer 1 (pin 2), pin 1 = drawer 2 (pin 5)
      final bytes = pin == 0
          ? [0x1B, 0x70, 0x00, duration ~/ 2, duration ~/ 2] // ESC p m t1 t2
          : [0x1B, 0x70, 0x01, duration ~/ 2, duration ~/ 2];
      return await printBytes(bytes);
    } catch (e, stackTrace) {
      return Failure(AppException.hardwareError('Open cash drawer failed', e, stackTrace));
    }
  }

  @override
  Future<Result<PrinterStatus>> getStatus() async {
    try {
      if (_status != PrinterConnectionStatus.connected || _socket == null) {
        return Success(PrinterStatus(
          isConnected: false,
          isOnline: false,
          hasPaper: false,
          isCoverOpen: false,
        ));
      }

      // Send real-time status request (ESC/POS)
      // This is printer-specific, basic implementation
      final statusBytes = [0x10, 0x04, 0x01]; // DLE EOT n (transmit printer status)
      _socket!.add(statusBytes);
      await _socket!.flush();

      // Read response (with timeout)
      // Note: Full implementation would parse the status bytes
      return Success(PrinterStatus(
        isConnected: true,
        isOnline: true,
        hasPaper: true,
        isCoverOpen: false,
      ));
    } catch (e, stackTrace) {
      return Failure(AppException.hardwareError('Get status failed', e, stackTrace));
    }
  }

  @override
  Future<Result<void>> initialize() async {
    return const Success(null);
  }

  @override
  void dispose() {
    _socket?.close();
    _statusController.close();
    _dataController.close();
  }

  void _updateStatus(PrinterConnectionStatus status) {
    _status = status;
    _statusController.add(status);
  }

  List<int> _encodeText(String text, {bool bold = false, bool underline = false, int size = 0, int align = 0}) {
    final bytes = <int>[];

    // Alignment
    if (align > 0) {
      bytes.addAll([0x1B, 0x61, align]); // ESC a n
    }

    // Size
    if (size > 0) {
      bytes.addAll([0x1D, 0x21, size]); // GS ! n
    }

    // Bold
    if (bold) {
      bytes.addAll([0x1B, 0x45, 0x01]); // ESC E n
    }

    // Underline
    if (underline) {
      bytes.addAll([0x1B, 0x2D, 0x01]); // ESC - n
    }

    // Text
    bytes.addAll(utf8.encode(text));

    // Reset styles
    if (bold) {
      bytes.addAll([0x1B, 0x45, 0x00]);
    }
    if (underline) {
      bytes.addAll([0x1B, 0x2D, 0x00]);
    }
    if (size > 0) {
      bytes.addAll([0x1D, 0x21, 0x00]);
    }
    if (align > 0) {
      bytes.addAll([0x1B, 0x61, 0x00]);
    }

    return bytes;
  }
}

class NetworkPrinterDevice {
  final String ip;
  final int port;
  final String? name;

  NetworkPrinterDevice({
    required this.ip,
    required this.port,
    this.name,
  });

  Map<String, dynamic> toMap() {
    return {
      'ip': ip,
      'port': port,
      'name': name,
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
}