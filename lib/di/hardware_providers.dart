import 'package:pabili/data/hardware/barcode_scanner_service.dart';
import 'package:pabili/data/hardware/bluetooth_printer_service.dart';
import 'package:pabili/data/hardware/cash_drawer_service.dart';
import 'package:pabili/data/hardware/network_printer_service.dart';
import 'package:pabili/data/hardware/receipt_printer_service.dart';
import 'package:pabili/data/hardware/usb_printer_service.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'hardware_providers.g.dart';

@riverpod
BluetoothPrinterService bluetoothPrinterService(BluetoothPrinterServiceRef ref) {
  return BluetoothPrinterService();
}

@riverpod
UsbPrinterService usbPrinterService(UsbPrinterServiceRef ref) {
  return UsbPrinterService();
}

@riverpod
NetworkPrinterService networkPrinterService(NetworkPrinterServiceRef ref) {
  return NetworkPrinterService();
}

@riverpod
ReceiptPrinterService receiptPrinterService(ReceiptPrinterServiceRef ref) {
  return ReceiptPrinterService(
    bluetoothPrinter: ref.watch(bluetoothPrinterServiceProvider),
    usbPrinter: ref.watch(usbPrinterServiceProvider),
    networkPrinter: ref.watch(networkPrinterServiceProvider),
    settingsRepository: ref.watch(settingsRepositoryProvider),
  );
}

@riverpod
BarcodeScannerService barcodeScannerService(BarcodeScannerServiceRef ref) {
  return BarcodeScannerService();
}

@riverpod
CashDrawerService cashDrawerService(CashDrawerServiceRef ref) {
  return CashDrawerService();
}

// Hardware manager to coordinate all hardware
@riverpod
HardwareManager hardwareManager(HardwareManagerRef ref) {
  return HardwareManager(
    bluetoothPrinter: ref.watch(bluetoothPrinterServiceProvider),
    usbPrinter: ref.watch(usbPrinterServiceProvider),
    networkPrinter: ref.watch(networkPrinterServiceProvider),
    receiptPrinter: ref.watch(receiptPrinterServiceProvider),
    barcodeScanner: ref.watch(barcodeScannerServiceProvider),
    cashDrawer: ref.watch(cashDrawerServiceProvider),
  );
}

class HardwareManager {
  final BluetoothPrinterService _bluetoothPrinter;
  final UsbPrinterService _usbPrinter;
  final NetworkPrinterService _networkPrinter;
  final ReceiptPrinterService _receiptPrinter;
  final BarcodeScannerService _barcodeScanner;
  final CashDrawerService _cashDrawer;

  HardwareManager({
    required BluetoothPrinterService bluetoothPrinter,
    required UsbPrinterService usbPrinter,
    required NetworkPrinterService networkPrinter,
    required ReceiptPrinterService receiptPrinter,
    required BarcodeScannerService barcodeScanner,
    required CashDrawerService cashDrawer,
  })  : _bluetoothPrinter = bluetoothPrinter,
        _usbPrinter = usbPrinter,
        _networkPrinter = networkPrinter,
        _receiptPrinter = receiptPrinter,
        _barcodeScanner = barcodeScanner,
        _cashDrawer = cashDrawer;

  BluetoothPrinterService get bluetoothPrinter => _bluetoothPrinter;
  UsbPrinterService get usbPrinter => _usbPrinter;
  NetworkPrinterService get networkPrinter => _networkPrinter;
  ReceiptPrinterService get receiptPrinter => _receiptPrinter;
  BarcodeScannerService get barcodeScanner => _barcodeScanner;
  CashDrawerService get cashDrawer => _cashDrawer;

  Future<void> initializeAll() async {
    await Future.wait([
      _bluetoothPrinter.initialize(),
      _usbPrinter.initialize(),
      _networkPrinter.initialize(),
      _barcodeScanner.initializeCameraScanner(),
      _cashDrawer.initializeViaPrinter(),
    ]);
    await _receiptPrinter.initialize();
  }

  void disposeAll() {
    _bluetoothPrinter.dispose();
    _usbPrinter.dispose();
    _networkPrinter.dispose();
    _barcodeScanner.dispose();
    _cashDrawer.dispose();
    _receiptPrinter.dispose();
  }
}