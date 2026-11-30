import 'dart:async';
import 'dart:typed_data';
import 'package:pabili/domain/value_objects/result.dart';

abstract class PrinterService {
  PrinterConnectionStatus get status;
  String? get connectedDeviceAddress;
  String? get connectedDeviceName;
  Stream<PrinterConnectionStatus> get statusStream;
  Stream<String> get dataStream;

  Future<Result<List<PrinterDevice>>> discoverDevices();
  Future<Result<void>> connect(String address, {String? name});
  Future<Result<void>> disconnect();
  Future<Result<void>> printBytes(Uint8List bytes);
  Future<Result<void>> printText(String text, {bool bold, bool underline, int size, int align});
  Future<Result<void>> feedPaper(int lines);
  Future<Result<void>> cutPaper({bool fullCut});
  Future<Result<void>> openCashDrawer({int pin, int duration});
  Future<Result<PrinterStatus>> getStatus();
  Future<Result<void>> initialize();
  void dispose();
}

abstract class PrinterDevice {
  String get id;
  String get name;
  Map<String, dynamic> toMap();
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

enum PrinterType { bluetooth, usb, network }

class PrinterConfig {
  final PrinterType type;
  final String? address;
  final String? name;
  final int? vendorId;
  final int? productId;
  final String? ip;
  final int? port;
  final int paperWidth;
  final bool autoCut;
  final String? cashDrawerPin;

  PrinterConfig({
    required this.type,
    this.address,
    this.name,
    this.vendorId,
    this.productId,
    this.ip,
    this.port,
    this.paperWidth = 58,
    this.autoCut = true,
    this.cashDrawerPin,
  });
}