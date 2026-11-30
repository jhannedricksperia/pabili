import 'dart:typed_data';
import 'package:pabili/data/hardware/bluetooth_printer_service.dart';
import 'package:pabili/data/hardware/network_printer_service.dart';
import 'package:pabili/data/hardware/printer_service.dart';
import 'package:pabili/data/hardware/usb_printer_service.dart';
import 'package:pabili/domain/entities/order.dart';
import 'package:pabili/domain/entities/product.dart';
import 'package:pabili/domain/repositories/settings_repository.dart';
import 'package:pabili/domain/value_objects/result.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'receipt_printer_service.g.dart';

@riverpod
ReceiptPrinterService receiptPrinterService(ReceiptPrinterServiceRef ref) {
  return ReceiptPrinterService(
    bluetoothPrinter: ref.watch(bluetoothPrinterServiceProvider),
    usbPrinter: ref.watch(usbPrinterServiceProvider),
    networkPrinter: ref.watch(networkPrinterServiceProvider),
    settingsRepository: ref.watch(settingsRepositoryProvider),
  );
}

class ReceiptPrinterService {
  final BluetoothPrinterService _bluetoothPrinter;
  final UsbPrinterService _usbPrinter;
  final NetworkPrinterService _networkPrinter;
  final SettingsRepository _settingsRepository;

  PrinterService? _currentPrinter;
  PrinterType? _currentPrinterType;

  ReceiptPrinterService({
    required BluetoothPrinterService bluetoothPrinter,
    required UsbPrinterService usbPrinter,
    required NetworkPrinterService networkPrinter,
    required SettingsRepository settingsRepository,
  })  : _bluetoothPrinter = bluetoothPrinter,
        _usbPrinter = usbPrinter,
        _networkPrinter = networkPrinter,
        _settingsRepository = settingsRepository;

  Future<Result<void>> initialize() async {
    final printerSettingsResult = await _settingsRepository.getPrinterSettings();
    if (printerSettingsResult.isFailure) return printerSettingsResult.map((_) => null);

    final settings = printerSettingsResult.value!;
    return await _connectToPrinter(settings);
  }

  Future<Result<void>> _connectToPrinter(PrinterSettings settings) async {
    // Disconnect current printer
    await _currentPrinter?.disconnect();

    switch (settings.connectionType) {
      case PrinterConnectionType.bluetooth:
        if (settings.bluetoothAddress != null) {
          _currentPrinter = _bluetoothPrinter;
          _currentPrinterType = PrinterType.bluetooth;
          return await _bluetoothPrinter.connect(settings.bluetoothAddress!, name: settings.bluetoothName);
        }
        break;
      case PrinterConnectionType.usb:
        // USB connection uses device ID
        _currentPrinter = _usbPrinter;
        _currentPrinterType = PrinterType.usb;
        // USB devices are connected by device ID, not address
        // This would need the device ID from settings
        break;
      case PrinterConnectionType.network:
        if (settings.networkIp != null) {
          _currentPrinter = _networkPrinter;
          _currentPrinterType = PrinterType.network;
          final address = '${settings.networkIp}:${settings.networkPort ?? 9100}';
          return await _networkPrinter.connect(address);
        }
        break;
    }

    return const Success(null);
  }

  Future<Result<void>> printReceipt(Order order, {
    bool isDuplicate = false,
    String? customHeader,
    String? customFooter,
  }) async {
    if (_currentPrinter == null) {
      return Failure(AppException.hardwareError('No printer connected'));
    }

    try {
      final settingsResult = await _settingsRepository.getAppSettings();
      final settings = settingsResult.value;

      final bytes = _buildReceiptBytes(order, settings!, isDuplicate: isDuplicate,
          customHeader: customHeader, customFooter: customFooter);

      final result = await _currentPrinter!.printBytes(bytes);
      if (result.isFailure) return result;

      // Cut paper if enabled
      final printerSettingsResult = await _settingsRepository.getPrinterSettings();
      if (printerSettingsResult.isSuccess && printerSettingsResult.value!.autoCut) {
        await _currentPrinter!.cutPaper();
      }

      return const Success(null);
    } catch (e, stackTrace) {
      return Failure(AppException.hardwareError('Failed to print receipt', e, stackTrace));
    }
  }

  Future<Result<void>> printRefundReceipt(Order order, Order refundOrder, {
    String? customHeader,
    String? customFooter,
  }) async {
    if (_currentPrinter == null) {
      return Failure(AppException.hardwareError('No printer connected'));
    }

    try {
      final settingsResult = await _settingsRepository.getAppSettings();
      final settings = settingsResult.value;

      final bytes = _buildRefundReceiptBytes(order, refundOrder, settings!,
          customHeader: customHeader, customFooter: customFooter);

      final result = await _currentPrinter!.printBytes(bytes);
      if (result.isFailure) return result;

      final printerSettingsResult = await _settingsRepository.getPrinterSettings();
      if (printerSettingsResult.isSuccess && printerSettingsResult.value!.autoCut) {
        await _currentPrinter!.cutPaper();
      }

      return const Success(null);
    } catch (e, stackTrace) {
      return Failure(AppException.hardwareError('Failed to print refund receipt', e, stackTrace));
    }
  }

  Future<Result<void>> printXReport(SalesSummaryReport report) async {
    if (_currentPrinter == null) {
      return Failure(AppException.hardwareError('No printer connected'));
    }

    try {
      final settingsResult = await _settingsRepository.getAppSettings();
      final settings = settingsResult.value;

      final bytes = _buildXReportBytes(report, settings!);

      final result = await _currentPrinter!.printBytes(bytes);
      if (result.isFailure) return result;

      final printerSettingsResult = await _settingsRepository.getPrinterSettings();
      if (printerSettingsResult.isSuccess && printerSettingsResult.value!.autoCut) {
        await _currentPrinter!.cutPaper();
      }

      return const Success(null);
    } catch (e, stackTrace) {
      return Failure(AppException.hardwareError('Failed to print X report', e, stackTrace));
    }
  }

  Future<Result<void>> printZReport(SalesSummaryReport report) async {
    if (_currentPrinter == null) {
      return Failure(AppException.hardwareError('No printer connected'));
    }

    try {
      final settingsResult = await _settingsRepository.getAppSettings();
      final settings = settingsResult.value;

      final bytes = _buildZReportBytes(report, settings!);

      final result = await _currentPrinter!.printBytes(bytes);
      if (result.isFailure) return result;

      final printerSettingsResult = await _settingsRepository.getPrinterSettings();
      if (printerSettingsResult.isSuccess && printerSettingsResult.value!.autoCut) {
        await _currentPrinter!.cutPaper();
      }

      return const Success(null);
    } catch (e, stackTrace) {
      return Failure(AppException.hardwareError('Failed to print Z report', e, stackTrace));
    }
  }

  Future<Result<void>> openCashDrawer() async {
    if (_currentPrinter == null) {
      return Failure(AppException.hardwareError('No printer connected'));
    }

    final printerSettingsResult = await _settingsRepository.getPrinterSettings();
    if (printerSettingsResult.isFailure) return printerSettingsResult.map((_) => null);

    final pin = int.tryParse(printerSettingsResult.value!.cashDrawerPin ?? '0') ?? 0;
    return await _currentPrinter!.openCashDrawer(pin: pin);
  }

  Future<Result<PrinterStatus>> getPrinterStatus() async {
    if (_currentPrinter == null) {
      return Success(PrinterStatus(
        isConnected: false,
        isOnline: false,
        hasPaper: false,
        isCoverOpen: false,
      ));
    }
    return await _currentPrinter!.getStatus();
  }

  Uint8List _buildReceiptBytes(Order order, AppSettings settings, {
    bool isDuplicate = false,
    String? customHeader,
    String? customFooter,
  }) {
    final bytes = <int>[];
    final width = settings.receiptWidth == 80 ? 48 : 32; // Characters per line

    // Initialize
    bytes.addAll([0x1B, 0x40]); // ESC @ - Initialize printer

    // Header
    if (customHeader != null) {
      bytes.addAll(_centerText(customHeader, width));
    } else if (settings.receiptHeader.isNotEmpty) {
      bytes.addAll(_centerText(settings.receiptHeader, width));
    }

    bytes.addAll(_centerText(settings.businessName, width, bold: true, size: 1));
    if (settings.businessAddress.isNotEmpty) {
      bytes.addAll(_centerText(settings.businessAddress, width));
    }
    if (settings.businessPhone.isNotEmpty) {
      bytes.addAll(_centerText('Tel: ${settings.businessPhone}', width));
    }
    if (settings.businessTin.isNotEmpty) {
      bytes.addAll(_centerText('TIN: ${settings.businessTin}', width));
    }

    bytes.addAll(_line(width));
    bytes.addAll(_centerText('SALES RECEIPT', width, bold: true));
    if (isDuplicate) {
      bytes.addAll(_centerText('*** DUPLICATE ***', width, bold: true));
    }
    bytes.addAll(_line(width));

    // Order info
    bytes.addAll(_twoColumn('Order #:', order.orderNumber, width));
    bytes.addAll(_twoColumn('Date:', _formatDateTime(order.createdAt), width));
    bytes.addAll(_twoColumn('Cashier:', order.cashierName, width));
    if (order.customerName != null) {
      bytes.addAll(_twoColumn('Customer:', order.customerName!, width));
    }
    bytes.addAll(_line(width));

    // Items
    bytes.addAll(_centerText('ITEMS', width, bold: true, underline: true));
    bytes.addAll(_line(width, thin: true));

    for (final item in order.items) {
      // Item name
      bytes.addAll(_text(item.productName, width, bold: true));
      // Quantity x Price
      bytes.addAll(_twoColumn(
        '${item.quantity.toStringAsFixed(item.quantity == item.quantity.roundToDouble() ? 0 : 2)} x ${_formatCurrency(item.unitPrice, settings.currency)}',
        _formatCurrency(item.totalPrice, settings.currency),
        width,
      ));

      // Discount
      if (item.discountAmount > 0) {
        bytes.addAll(_twoColumn('  Discount:', '-${_formatCurrency(item.discountAmount, settings.currency)}', width));
      }

      // Variant
      if (item.variantName != null) {
        bytes.addAll(_text('  ${item.variantName!}', width, size: -1));
      }
    }

    bytes.addAll(_line(width));

    // Totals
    if (settings.showDiscountOnReceipt && order.discountAmount > 0) {
      bytes.addAll(_twoColumn('Subtotal:', _formatCurrency(order.subtotal + order.discountAmount, settings.currency), width));
      bytes.addAll(_twoColumn('Discount:', '-${_formatCurrency(order.discountAmount, settings.currency)}', width));
    } else {
      bytes.addAll(_twoColumn('Subtotal:', _formatCurrency(order.subtotal, settings.currency), width));
    }

    if (settings.showTaxOnReceipt && order.taxAmount > 0) {
      bytes.addAll(_twoColumn('Tax (${(settings.defaultTaxRate * 100).toStringAsFixed(2)}%):', _formatCurrency(order.taxAmount, settings.currency), width));
    }

    bytes.addAll(_line(width, thin: true));
    bytes.addAll(_twoColumn('TOTAL:', _formatCurrency(order.totalAmount, settings.currency), width, bold: true, size: 1));
    bytes.addAll(_line(width));

    // Payments
    bytes.addAll(_centerText('PAYMENTS', width, bold: true, underline: true));
    bytes.addAll(_line(width, thin: true));

    for (final payment in order.payments) {
      bytes.addAll(_twoColumn(
        '${payment.method.displayName}:',
        _formatCurrency(payment.amount, settings.currency),
        width,
      ));
      if (payment.referenceNumber != null) {
        bytes.addAll(_text('  Ref: ${payment.referenceNumber}', width, size: -1));
      }
    }

    if (order.changeAmount > 0) {
      bytes.addAll(_line(width, thin: true));
      bytes.addAll(_twoColumn('Change:', _formatCurrency(order.changeAmount, settings.currency), width, bold: true));
    }

    bytes.addAll(_line(width));

    // Footer
    if (customFooter != null) {
      bytes.addAll(_centerText(customFooter, width));
    } else if (settings.receiptFooter.isNotEmpty) {
      bytes.addAll(_centerText(settings.receiptFooter, width));
    }

    bytes.addAll(_centerText('Thank you for your purchase!', width));

    // Feed and cut
    bytes.addAll([0x1B, 0x64, 0x03]); // Feed 3 lines

    return Uint8List.fromList(bytes);
  }

  Uint8List _buildRefundReceiptBytes(Order originalOrder, Order refundOrder, AppSettings settings, {
    String? customHeader,
    String? customFooter,
  }) {
    final bytes = <int>[];
    final width = settings.receiptWidth == 80 ? 48 : 32;

    bytes.addAll([0x1B, 0x40]);

    if (customHeader != null) {
      bytes.addAll(_centerText(customHeader, width));
    }

    bytes.addAll(_centerText(settings.businessName, width, bold: true, size: 1));
    bytes.addAll(_centerText('REFUND RECEIPT', width, bold: true));
    bytes.addAll(_line(width));

    bytes.addAll(_twoColumn('Original Order #:', originalOrder.orderNumber, width));
    bytes.addAll(_twoColumn('Refund Order #:', refundOrder.orderNumber, width));
    bytes.addAll(_twoColumn('Date:', _formatDateTime(refundOrder.createdAt), width));
    bytes.addAll(_twoColumn('Cashier:', refundOrder.cashierName, width));
    bytes.addAll(_line(width));

    bytes.addAll(_centerText('REFUNDED ITEMS', width, bold: true, underline: true));
    bytes.addAll(_line(width, thin: true));

    for (final item in refundOrder.items) {
      bytes.addAll(_text(item.productName, width, bold: true));
      bytes.addAll(_twoColumn(
        '${item.quantity.toStringAsFixed(0)} x ${_formatCurrency(item.unitPrice, settings.currency)}',
        _formatCurrency(item.totalPrice, settings.currency),
        width,
      ));
    }

    bytes.addAll(_line(width));
    bytes.addAll(_twoColumn('REFUND TOTAL:', _formatCurrency(refundOrder.totalAmount, settings.currency), width, bold: true, size: 1));
    bytes.addAll(_line(width));

    bytes.addAll(_centerText('PAYMENT METHOD: ${refundOrder.payments.first.method.displayName}', width));
    if (refundOrder.payments.first.referenceNumber != null) {
      bytes.addAll(_centerText('Ref: ${refundOrder.payments.first.referenceNumber!}', width));
    }

    bytes.addAll(_line(width));

    if (customFooter != null) {
      bytes.addAll(_centerText(customFooter, width));
    } else if (settings.receiptFooter.isNotEmpty) {
      bytes.addAll(_centerText(settings.receiptFooter, width));
    }

    bytes.addAll([0x1B, 0x64, 0x03]);

    return Uint8List.fromList(bytes);
  }

  Uint8List _buildXReportBytes(SalesSummaryReport report, AppSettings settings) {
    final bytes = <int>[];
    final width = settings.receiptWidth == 80 ? 48 : 32;

    bytes.addAll([0x1B, 0x40]);
    bytes.addAll(_centerText(settings.businessName, width, bold: true, size: 1));
    bytes.addAll(_centerText('X REPORT (Read Only)', width, bold: true));
    bytes.addAll(_line(width));
    bytes.addAll(_twoColumn('Date:', _formatDate(report.date), width));
    bytes.addAll(_twoColumn('Shift:', report.shiftNumber?.toString() ?? 'N/A', width));
    bytes.addAll(_line(width));

    bytes.addAll(_centerText('SALES SUMMARY', width, bold: true, underline: true));
    bytes.addAll(_line(width, thin: true));
    bytes.addAll(_twoColumn('Total Orders:', report.totalOrders.toString(), width));
    bytes.addAll(_twoColumn('Total Items:', report.totalItems.toString(), width));
    bytes.addAll(_twoColumn('Gross Sales:', _formatCurrency(report.grossSales, settings.currency), width));
    bytes.addAll(_twoColumn('Discounts:', _formatCurrency(report.totalDiscounts, settings.currency), width));
    bytes.addAll(_twoColumn('Tax:', _formatCurrency(report.totalTax, settings.currency), width));
    bytes.addAll(_line(width, thin: true));
    bytes.addAll(_twoColumn('NET SALES:', _formatCurrency(report.netSales, settings.currency), width, bold: true, size: 1));
    bytes.addAll(_line(width));

    bytes.addAll(_centerText('PAYMENT METHODS', width, bold: true, underline: true));
    bytes.addAll(_line(width, thin: true));
    for (final payment in report.paymentBreakdown) {
      bytes.addAll(_twoColumn(
        payment.method.displayName,
        _formatCurrency(payment.amount, settings.currency),
        width,
      ));
    }
    bytes.addAll(_line(width));

    bytes.addAll([0x1B, 0x64, 0x03]);

    return Uint8List.fromList(bytes);
  }

  Uint8List _buildZReportBytes(SalesSummaryReport report, AppSettings settings) {
    final bytes = <int>[];
    final width = settings.receiptWidth == 80 ? 48 : 32;

    bytes.addAll([0x1B, 0x40]);
    bytes.addAll(_centerText(settings.businessName, width, bold: true, size: 1));
    bytes.addAll(_centerText('Z REPORT (End of Day)', width, bold: true));
    bytes.addAll(_line(width));
    bytes.addAll(_twoColumn('Date:', _formatDate(report.date), width));
    bytes.addAll(_twoColumn('Shift:', report.shiftNumber?.toString() ?? 'N/A', width));
    bytes.addAll(_line(width));

    bytes.addAll(_centerText('SALES SUMMARY', width, bold: true, underline: true));
    bytes.addAll(_line(width, thin: true));
    bytes.addAll(_twoColumn('Total Orders:', report.totalOrders.toString(), width));
    bytes.addAll(_twoColumn('Total Items:', report.totalItems.toString(), width));
    bytes.addAll(_twoColumn('Gross Sales:', _formatCurrency(report.grossSales, settings.currency), width));
    bytes.addAll(_twoColumn('Discounts:', _formatCurrency(report.totalDiscounts, settings.currency), width));
    bytes.addAll(_twoColumn('Tax:', _formatCurrency(report.totalTax, settings.currency), width));
    bytes.addAll(_line(width, thin: true));
    bytes.addAll(_twoColumn('NET SALES:', _formatCurrency(report.netSales, settings.currency), width, bold: true, size: 1));
    bytes.addAll(_line(width));

    bytes.addAll(_centerText('PAYMENT METHODS', width, bold: true, underline: true));
    bytes.addAll(_line(width, thin: true));
    for (final payment in report.paymentBreakdown) {
      bytes.addAll(_twoColumn(
        payment.method.displayName,
        _formatCurrency(payment.amount, settings.currency),
        width,
      ));
    }
    bytes.addAll(_line(width));

    bytes.addAll(_centerText('*** END OF DAY REPORT ***', width, bold: true));
    bytes.addAll([0x1B, 0x64, 0x03]);

    return Uint8List.fromList(bytes);
  }

  List<int> _centerText(String text, int width, {bool bold = false, bool underline = false, int size = 0}) {
    final bytes = <int>[];
    bytes.addAll([0x1B, 0x61, 0x01]); // Center align
    if (bold) bytes.addAll([0x1B, 0x45, 0x01]);
    if (underline) bytes.addAll([0x1B, 0x2D, 0x01]);
    if (size > 0) bytes.addAll([0x1D, 0x21, size]);
    bytes.addAll(text.codeUnits);
    if (bold) bytes.addAll([0x1B, 0x45, 0x00]);
    if (underline) bytes.addAll([0x1B, 0x2D, 0x00]);
    if (size > 0) bytes.addAll([0x1D, 0x21, 0x00]);
    bytes.addAll([0x1B, 0x61, 0x00]); // Reset align
    bytes.add(0x0A); // New line
    return bytes;
  }

  List<int> _text(String text, int width, {bool bold = false, int size = 0}) {
    final bytes = <int>[];
    if (bold) bytes.addAll([0x1B, 0x45, 0x01]);
    if (size > 0) bytes.addAll([0x1D, 0x21, size]);
    if (size < 0) bytes.addAll([0x1B, 0x21, 0x10]); // Small text
    bytes.addAll(text.codeUnits);
    if (bold) bytes.addAll([0x1B, 0x45, 0x00]);
    if (size > 0) bytes.addAll([0x1D, 0x21, 0x00]);
    if (size < 0) bytes.addAll([0x1B, 0x21, 0x00]);
    bytes.add(0x0A);
    return bytes;
  }

  List<int> _twoColumn(String left, String right, int width, {bool bold = false, int size = 0}) {
    final leftWidth = (width * 0.6).round();
    final rightWidth = width - leftWidth;

    final leftText = left.length > leftWidth ? left.substring(0, leftWidth) : left.padRight(leftWidth);
    final rightText = right.length > rightWidth ? right.substring(0, rightWidth) : right.padLeft(rightWidth);

    final bytes = <int>[];
    if (bold) bytes.addAll([0x1B, 0x45, 0x01]);
    if (size > 0) bytes.addAll([0x1D, 0x21, size]);
    bytes.addAll(leftText.codeUnits);
    bytes.addAll(rightText.codeUnits);
    if (bold) bytes.addAll([0x1B, 0x45, 0x00]);
    if (size > 0) bytes.addAll([0x1D, 0x21, 0x00]);
    bytes.add(0x0A);
    return bytes;
  }

  List<int> _line(int width, {bool thin = false}) {
    final char = thin ? '-' : '=';
    final bytes = <int>[];
    bytes.addAll([0x1B, 0x61, 0x00]); // Left align
    bytes.addAll(List.filled(width, char.codeUnitAt(0)));
    bytes.add(0x0A);
    return bytes;
  }

  String _formatCurrency(double amount, String currency) {
    switch (currency) {
      case 'PHP':
        return '₱${amount.toStringAsFixed(2)}';
      case 'USD':
        return '\$${amount.toStringAsFixed(2)}';
      default:
        return '${amount.toStringAsFixed(2)} $currency';
    }
  }

  String _formatDateTime(DateTime dateTime) {
    return '${dateTime.day.toString().padLeft(2, '0')}/${dateTime.month.toString().padLeft(2, '0')}/${dateTime.year} '
        '${dateTime.hour.toString().padLeft(2, '0')}:${dateTime.minute.toString().padLeft(2, '0')}';
  }

  String _formatDate(DateTime date) {
    return '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
  }

  void dispose() {
    _currentPrinter?.dispose();
  }
}