import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../presentation/design_system/components/pabili_card.dart';
import '../../../../presentation/design_system/components/pabili_button.dart';
import '../../../../presentation/design_system/components/pabili_input.dart';
import '../../../../presentation/design_system/themes/app_theme.dart';
import '../../../../di/providers.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final appSettingsAsync = ref.watch(settingsRepositoryProvider.select((r) => r.getAppSettings()));
    final receiptSettingsAsync = ref.watch(receiptSettingsProvider);
    final hardwareSettingsAsync = ref.watch(settingsRepositoryProvider.select((r) => r.getHardwareSettings()));

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.all(DesignTokens.space4),
        children: [
          // Appearance
          _buildSectionHeader(context, 'Appearance'),
          const SizedBox(height: DesignTokens.space3),
          appSettingsAsync.when(
            data: (settings) => Column(
              children: [
                SwitchListTile(
                  title: const Text('Dark Mode'),
                  subtitle: const Text('Use dark theme'),
                  value: settings.darkMode,
                  onChanged: (value) => _updateSetting(ref, 'dark_mode', value),
                ),
                SwitchListTile(
                  title: const Text('Sound Effects'),
                  subtitle: const Text('Play sounds on actions'),
                  value: settings.soundEnabled,
                  onChanged: (value) => _updateSetting(ref, 'sound_enabled', value),
                ),
                SwitchListTile(
                  title: const Text('Haptic Feedback'),
                  subtitle: const Text('Vibrate on button press'),
                  value: settings.hapticEnabled,
                  onChanged: (value) => _updateSetting(ref, 'haptic_enabled', value),
                ),
                ListTile(
                  title: const Text('Language'),
                  subtitle: Text(settings.language),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => _showLanguageDialog(context, ref),
                ),
                ListTile(
                  title: const Text('Currency'),
                  subtitle: Text(settings.currency),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => _showCurrencyDialog(context, ref),
                ),
              ],
            ),
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (_, __) => const Text('Error loading settings'),
          ),

          const SizedBox(height: DesignTokens.space6),

          // Receipt
          _buildSectionHeader(context, 'Receipt'),
          const SizedBox(height: DesignTokens.space3),
          receiptSettingsAsync.when(
            data: (settings) => Column(
              children: [
                SwitchListTile(
                  title: const Text('Auto Print'),
                  subtitle: const Text('Print receipt automatically after sale'),
                  value: settings.autoPrint,
                  onChanged: (value) => _updateReceiptSetting(ref, 'auto_print', value),
                ),
                SwitchListTile(
                  title: const Text('Show Tax'),
                  subtitle: const Text('Display tax breakdown on receipt'),
                  value: settings.showTax,
                  onChanged: (value) => _updateReceiptSetting(ref, 'show_tax', value),
                ),
                SwitchListTile(
                  title: const Text('Show Discount'),
                  subtitle: const Text('Display discounts on receipt'),
                  value: settings.showDiscount,
                  onChanged: (value) => _updateReceiptSetting(ref, 'show_discount', value),
                ),
                ListTile(
                  title: const Text('Header Text'),
                  subtitle: Text(settings.header),
                  trailing: const Icon(Icons.edit),
                  onTap: () => _editReceiptText(context, ref, 'header', settings.header),
                ),
                ListTile(
                  title: const Text('Footer Text'),
                  subtitle: Text(settings.footer),
                  trailing: const Icon(Icons.edit),
                  onTap: () => _editReceiptText(context, ref, 'footer', settings.footer),
                ),
                ListTile(
                  title: const Text('Receipt Width'),
                  subtitle: Text('${settings.width} characters'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => _editReceiptWidth(context, ref, settings.width),
                ),
              ],
            ),
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (_, __) => const Text('Error'),
          ),

          const SizedBox(height: DesignTokens.space6),

          // Tax & Business
          _buildSectionHeader(context, 'Tax & Business'),
          const SizedBox(height: DesignTokens.space3),
          appSettingsAsync.when(
            data: (settings) => Column(
              children: [
                ListTile(
                  title: const Text('Default Tax Rate'),
                  subtitle: Text('${(settings.taxRate * 100).toStringAsFixed(1)}%'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => _editTaxRate(context, ref, settings.taxRate),
                ),
              ],
            ),
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (_, __) => const Text('Error'),
          ),

          const SizedBox(height: DesignTokens.space6),

          // Data & Sync
          _buildSectionHeader(context, 'Data & Sync'),
          const SizedBox(height: DesignTokens.space3),
          ListTile(
            title: const Text('Sync Now'),
            subtitle: const Text('Manually trigger data synchronization'),
            leading: const Icon(Icons.sync),
            onTap: () => ref.read(syncServiceProvider).forceSync(),
          ),
          ListTile(
            title: const Text('Export Data'),
            subtitle: const Text('Export all data to file'),
            leading: const Icon(Icons.file_download),
            onTap: _exportData,
          ),
          ListTile(
            title: const Text('Clear Local Data'),
            subtitle: const Text('Remove all local data (requires re-sync)'),
            leading: Icon(Icons.delete_forever, color: theme.colorScheme.error),
            onTap: _clearLocalData,
          ),

          const SizedBox(height: DesignTokens.space6),

          // About
          _buildSectionHeader(context, 'About'),
          const SizedBox(height: DesignTokens.space3),
          PabiliCard.filled(
            padding: const EdgeInsets.all(DesignTokens.space4),
            child: Column(
              children: [
                Text(AppConstants.appName, style: theme.textTheme.headlineSmall?.copyWith(fontWeight: DesignTokens.weightBold)),
                const SizedBox(height: DesignTokens.space1),
                Text('Version ${AppConstants.appVersion}', style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
                const SizedBox(height: DesignTokens.space1),
                Text('POS System for Android', style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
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

  void _updateSetting(WidgetRef ref, String key, dynamic value) {
    ref.read(settingsRepositoryProvider).saveAppSettings(AppSettings(
      soundEnabled: key == 'sound_enabled' ? value : true,
      hapticEnabled: key == 'haptic_enabled' ? value : true,
      darkMode: key == 'dark_mode' ? value : false,
      language: 'en',
      currency: 'PHP',
      taxRate: 0.12,
    ));
  }

  void _updateReceiptSetting(WidgetRef ref, String key, bool value) {
    // Update receipt settings
  }

  void _showLanguageDialog(BuildContext context, WidgetRef ref) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Select Language'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: AppConstants.supportedLocales.map((locale) {
            return ListTile(
              title: Text(locale.languageCode),
              onTap: () {
                _updateSetting(ref, 'language', locale.languageCode);
                Navigator.pop(context);
              },
            );
          }).toList(),
        ),
      ),
    );
  }

  void _showCurrencyDialog(BuildContext context, WidgetRef ref) {
    // Similar to language
  }

  void _editReceiptText(BuildContext context, WidgetRef ref, String field, String current) {
    final controller = TextEditingController(text: current);
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Edit ${field.capitalize()}'),
        content: TextField(controller: controller, maxLines: 3, decoration: const InputDecoration(hintText: 'Enter text')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          TextButton(onPressed: () { Navigator.pop(context); }, child: const Text('Save')),
        ],
      ),
    );
  }

  void _editReceiptWidth(BuildContext context, WidgetRef ref, int current) {
    // Edit width dialog
  }

  void _editTaxRate(BuildContext context, WidgetRef ref, double current) {
    // Edit tax rate dialog
  }

  void _exportData() {
    // Export logic
  }

  void _clearLocalData() {
    // Clear with confirmation
  }
}

extension StringExtension on String {
  String capitalize() => isEmpty ? this : '${this[0].toUpperCase()}${substring(1)}';
}