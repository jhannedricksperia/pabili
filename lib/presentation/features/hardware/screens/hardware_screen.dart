import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_bluetooth_serial/flutter_bluetooth_serial.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../presentation/design_system/components/pabili_card.dart';
import '../../../../presentation/design_system/components/pabili_button.dart';
import '../../../../presentation/design_system/components/pabili_input.dart';
import '../../../../di/providers.dart';

class HardwareScreen extends ConsumerStatefulWidget {
  const HardwareScreen({super.key});

  @override
  ConsumerState<HardwareScreen> createState() => _HardwareScreenState();
}

class _HardwareScreenState extends ConsumerState<HardwareScreen> {
  final FlutterBluetoothSerial _bluetooth = FlutterBluetoothSerial.instance;
  List<BluetoothDevice> _devices = [];
  bool _isScanning = false;

  @override
  void initState() {
    super.initState();
    _loadPairedDevices();
  }

  Future<void> _loadPairedDevices() async {
    try {
      final devices = await _bluetooth.getBondedDevices();
      setState(() => _devices = devices);
    } catch (e) {
      // Handle error
    }
  }

  Future<void> _scanForDevices() async {
    setState(() => _isScanning = true);
    try {
      _bluetooth.startDiscovery().listen((r) {
        if (!mounted) return;
        setState(() {
          if (!_devices.any((d) => d.address == r.device.address)) {
            _devices.add(r.device);
          }
        });
      }).onDone(() {
        if (mounted) setState(() => _isScanning = false);
      });
    } catch (e) {
      if (mounted) setState(() => _isScanning = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final printerState = ref.watch(printerProvider);
    final scannerState = ref.watch(scannerProvider);
    final hardwareSettingsAsync = ref.watch(settingsRepositoryProvider.select((r) => r.getHardwareSettings()));

    return Scaffold(
      appBar: AppBar(title: const Text('Hardware')),
      body: ListView(
        padding: const EdgeInsets.all(DesignTokens.space4),
        children: [
          // Printer Section
          _buildSectionHeader(context, 'Thermal Printer'),
          const SizedBox(height: DesignTokens.space3),
          PabiliCard.elevated(
            padding: const EdgeInsets.all(DesignTokens.space4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: printerState.isConnected
                            ? DesignTokens.success.withValues(alpha: 0.15)
                            : theme.colorScheme.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(DesignTokens.radiusMd),
                      ),
                      child: Icon(
                        Icons.print,
                        color: printerState.isConnected ? DesignTokens.success : theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(width: DesignTokens.space3),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            printerState.isConnected ? 'Connected' : 'Not Connected',
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: DesignTokens.weightSemiBold,
                              color: printerState.isConnected ? DesignTokens.success : theme.colorScheme.onSurface,
                            ),
                          ),
                          if (printerState.deviceName != null)
                            Text(
                              printerState.deviceName!,
                              style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                            ),
                        ],
                      ),
                    ),
                    if (printerState.isConnected)
                      PabiliButton.outline(
                        label: 'Disconnect',
                        onPressed: () => ref.read(printerProvider.notifier).disconnect(),
                      )
                    else
                      PabiliButton.primary(
                        label: 'Connect',
                        onPressed: _showPrinterDialog,
                      ),
                  ],
                ),
                if (printerState.error != null) ...[
                  const SizedBox(height: DesignTokens.space3),
                  Container(
                    padding: const EdgeInsets.all(DesignTokens.space3),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.errorContainer,
                      borderRadius: BorderRadius.circular(DesignTokens.radiusMd),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.error, color: theme.colorScheme.error),
                        const SizedBox(width: DesignTokens.space2),
                        Expanded(child: Text(printerState.error!, style: TextStyle(color: theme.colorScheme.error))),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: DesignTokens.space3),
                PabiliButton.outline(
                  label: 'Test Print',
                  icon: Icons.print,
                  isFullWidth: true,
                  onPressed: printerState.isConnected ? _testPrint : null,
                ),
              ],
            ),
          ),

          const SizedBox(height: DesignTokens.space6),

          // Scanner Section
          _buildSectionHeader(context, 'Barcode Scanner'),
          const SizedBox(height: DesignTokens.space3),
          PabiliCard.elevated(
            padding: const EdgeInsets.all(DesignTokens.space4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: scannerState.isScanning
                            ? theme.colorScheme.primary.withValues(alpha: 0.15)
                            : theme.colorScheme.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(DesignTokens.radiusMd),
                      ),
                      child: Icon(
                        Icons.qr_code_scanner,
                        color: scannerState.isScanning ? theme.colorScheme.primary : theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(width: DesignTokens.space3),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            scannerState.isScanning ? 'Scanning...' : 'Ready',
                            style: theme.textTheme.titleMedium?.copyWith(fontWeight: DesignTokens.weightSemiBold),
                          ),
                          if (scannerState.lastScannedCode != null)
                            Text(
                              'Last: ${scannerState.lastScannedCode}',
                              style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                            ),
                        ],
                      ),
                    ),
                    PabiliButton(
                      variant: scannerState.isScanning ? ButtonVariant.secondary : ButtonVariant.primary,
                      label: scannerState.isScanning ? 'Stop' : 'Scan',
                      icon: scannerState.isScanning ? Icons.stop : Icons.qr_code_scanner,
                      onPressed: scannerState.isScanning
                          ? () => ref.read(scannerProvider.notifier).stopScanning()
                          : () => _startCameraScanner(),
                    ),
                  ],
                ),
                const SizedBox(height: DesignTokens.space3),
                Row(
                  children: [
                    Expanded(
                      child: PabiliButton.outline(
                        label: 'Bluetooth Scanner',
                        icon: Icons.bluetooth,
                        isFullWidth: true,
                        onPressed: _showBluetoothScannerDialog,
                      ),
                    ),
                    const SizedBox(width: DesignTokens.space3),
                    Expanded(
                      child: PabiliButton.outline(
                        label: 'USB Scanner',
                        icon: Icons.usb,
                        isFullWidth: true,
                        onPressed: _showUsbScannerDialog,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          const SizedBox(height: DesignTokens.space6),

          // Cash Drawer
          _buildSectionHeader(context, 'Cash Drawer'),
          const SizedBox(height: DesignTokens.space3),
          hardwareSettingsAsync.when(
            data: (settings) => PabiliCard.elevated(
              padding: const EdgeInsets.all(DesignTokens.space4),
              child: Column(
                children: [
                  SwitchListTile(
                    title: const Text('Enable Cash Drawer'),
                    subtitle: const Text('Open drawer on cash payment'),
                    value: settings.cashDrawerEnabled,
                    onChanged: (value) => _updateHardwareSetting('cash_drawer_enabled', value),
                  ),
                  const Divider(),
                  ListTile(
                    title: const Text('Test Cash Drawer'),
                    leading: const Icon(Icons.account_balance_wallet),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: _testCashDrawer,
                  ),
                ],
              ),
            ),
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (_, __) => const Text('Error'),
          ),

          const SizedBox(height: DesignTokens.space6),

          // Paired Devices
          _buildSectionHeader(context, 'Paired Bluetooth Devices'),
          const SizedBox(height: DesignTokens.space3),
          PabiliCard.elevated(
            padding: const EdgeInsets.all(DesignTokens.space4),
            child: Column(
              children: [
                if (_isScanning)
                  const LinearProgressIndicator(),
                if (!_isScanning)
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      PabiliButton.outline(
                        label: 'Scan for Devices',
                        icon: Icons.search,
                        onPressed: _scanForDevices,
                      ),
                    ],
                  ),
                const SizedBox(height: DesignTokens.space3),
                if (_devices.isEmpty)
                  Text('No paired devices', style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant))
                else
                  ..._devices.map((device) => ListTile(
                    leading: const Icon(Icons.bluetooth),
                    title: Text(device.name ?? 'Unknown'),
                    subtitle: Text(device.address),
                    trailing: PabiliButton.outline(
                      label: 'Connect',
                      size: ButtonSize.sm,
                      onPressed: () => _connectPrinter(device),
                    ),
                  )),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionHeader(BuildContext context, String title) {
    final theme = Theme.of(context);
    return Text(title, style: theme.textTheme.titleLarge?.copyWith(fontWeight: DesignTokens.weightBold));
  }

  void _showPrinterDialog() {
    // Show printer connection dialog
  }

  void _connectPrinter(BluetoothDevice device) {
    ref.read(printerProvider.notifier).connect(device.name ?? 'Printer', device.address, PrinterType.bluetooth);
  }

  void _testPrint() {
    // Send test print
  }

  void _startCameraScanner() {
    ref.read(scannerProvider.notifier).startScanning(ScannerType.camera);
    // Would integrate with mobile_scanner
  }

  void _showBluetoothScannerDialog() {
    // Dialog for bluetooth scanner
  }

  void _showUsbScannerDialog() {
    // Dialog for USB scanner
  }

  void _testCashDrawer() {
    // Test cash drawer kick
  }

  void _updateHardwareSetting(String key, bool value) {
    // Update setting
  }
}