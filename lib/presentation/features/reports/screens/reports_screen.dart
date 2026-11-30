import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../presentation/design_system/components/pabili_card.dart';
import '../../../../presentation/design_system/components/pabili_button.dart';
import '../../../../di/providers.dart';

class ReportsScreen extends ConsumerStatefulWidget {
  const ReportsScreen({super.key});

  @override
  ConsumerState<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends ConsumerState<ReportsScreen> {
  DateTime _startDate = DateTime.now().subtract(const Duration(days: 7));
  DateTime _endDate = DateTime.now();
  String _selectedReport = 'sales';

  static const _reports = [
    ('sales', 'Sales Summary', Icons.attach_money),
    ('products', 'Top Products', Icons.trending_up),
    ('payments', 'Payment Methods', Icons.payment),
    ('hourly', 'Hourly Sales', Icons.schedule),
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Reports'),
        actions: [
          IconButton(
            icon: const Icon(Icons.file_download),
            onPressed: _exportReport,
            tooltip: 'Export',
          ),
        ],
      ),
      body: Column(
        children: [
          // Date Range Selector
          Container(
            padding: const EdgeInsets.all(DesignTokens.space4),
            decoration: BoxDecoration(
              color: theme.colorScheme.surface,
              border: Border(bottom: BorderSide(color: theme.colorScheme.outlineVariant)),
            ),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: _DatePickerButton(
                        label: 'From',
                        date: _startDate,
                        onTap: () => _pickDate(context, true),
                      ),
                    ),
                    const SizedBox(width: DesignTokens.space3),
                    Expanded(
                      child: _DatePickerButton(
                        label: 'To',
                        date: _endDate,
                        onTap: () => _pickDate(context, false),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: DesignTokens.space3),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: _reports.map((report) {
                      final (value, label, icon) = report;
                      final isSelected = _selectedReport == value;
                      return Padding(
                        padding: const EdgeInsets.only(right: DesignTokens.space2),
                        child: FilterChip(
                          avatar: Icon(icon, size: 18, color: isSelected ? theme.colorScheme.onPrimary : theme.colorScheme.onSurfaceVariant),
                          label: Text(label),
                          selected: isSelected,
                          onSelected: (_) => setState(() => _selectedReport = value),
                          selectedColor: theme.colorScheme.primaryContainer,
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ],
            ),
          ),

          // Report Content
          Expanded(
            child: _buildReportContent(),
          ),
        ],
      ),
    );
  }

  Widget _buildReportContent() {
    switch (_selectedReport) {
      case 'sales':
        return _SalesReport(startDate: _startDate, endDate: _endDate);
      case 'products':
        return _TopProductsReport(startDate: _startDate, endDate: _endDate);
      case 'payments':
        return _PaymentsReport(startDate: _startDate, endDate: _endDate);
      case 'hourly':
        return _HourlyReport(date: _startDate);
      default:
        return const Center(child: Text('Select a report'));
    }
  }

  Future<void> _pickDate(BuildContext context, bool isStart) async {
    final date = await showDatePicker(
      context: context,
      initialDate: isStart ? _startDate : _endDate,
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
    );
    if (date != null) {
      setState(() {
        if (isStart) _startDate = date;
        else _endDate = date;
      });
    }
  }

  void _exportReport() {
    // Export logic
  }
}

class _DatePickerButton extends StatelessWidget {
  final String label;
  final DateTime date;
  final VoidCallback onTap;

  const _DatePickerButton({required this.label, required this.date, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(DesignTokens.radiusMd),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: DesignTokens.space3, vertical: DesignTokens.space2),
        decoration: BoxDecoration(
          border: Border.all(color: theme.colorScheme.outline),
          borderRadius: BorderRadius.circular(DesignTokens.radiusMd),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.calendar_today, size: 18, color: theme.colorScheme.onSurfaceVariant),
            const SizedBox(width: DesignTokens.space2),
            Text('$label: ${DateFormat('MMM d, y').format(date)}', style: theme.textTheme.labelLarge),
          ],
        ),
      ),
    );
  }
}

class _SalesReport extends ConsumerWidget {
  final DateTime startDate;
  final DateTime endDate;

  const _SalesReport({required this.startDate, required this.endDate});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final formatter = ref.watch(currencyFormatterProvider);
    final summaryAsync = ref.watch(orderRepositoryProvider.select((r) => r.getSalesSummary(startDate, endDate)));

    return summaryAsync.when(
      data: (summary) => SingleChildScrollView(
        padding: const EdgeInsets.all(DesignTokens.space4),
        child: Column(
          children: [
            _StatCard(title: 'Total Sales', value: formatter.format(summary.totalSales), icon: Icons.attach_money, color: DesignTokens.success),
            _StatCard(title: 'Net Sales', value: formatter.format(summary.netSales), icon: Icons.trending_up, color: DesignTokens.primary500),
            _StatCard(title: 'Total Discounts', value: formatter.format(summary.totalDiscounts), icon: Icons.discount, color: DesignTokens.warning),
            _StatCard(title: 'Total Tax', value: formatter.format(summary.totalTax), icon: Icons.receipt, color: DesignTokens.info),
            _StatCard(title: 'Orders', value: '${summary.totalOrders}', icon: Icons.shopping_cart, color: DesignTokens.secondary500),
            _StatCard(title: 'Items Sold', value: '${summary.totalItems}', icon: Icons.inventory, color: DesignTokens.primary500),
            _StatCard(title: 'Avg Order Value', value: formatter.format(summary.averageOrderValue), icon: Icons.analytics, color: DesignTokens.primary500),
          ],
        ),
      ),
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (_, __) => Center(child: Text('Error loading report')),
    );
  }
}

class _TopProductsReport extends ConsumerWidget {
  final DateTime startDate;
  final DateTime endDate;

  const _TopProductsReport({required this.startDate, required this.endDate});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final formatter = ref.watch(currencyFormatterProvider);
    final topProductsAsync = ref.watch(orderRepositoryProvider.select((r) => r.getTopProducts(startDate, endDate, limit: 20)));

    return topProductsAsync.when(
      data: (products) {
        if (products.isEmpty) {
          return Center(child: Text('No sales data for this period'));
        }
        return ListView.builder(
          padding: const EdgeInsets.all(DesignTokens.space4),
          itemCount: products.length,
          itemBuilder: (context, index) {
            final product = products[index];
            return PabiliCard.filled(
              padding: const EdgeInsets.all(DesignTokens.space3),
              child: Row(
                children: [
                  SizedBox(
                    width: 40,
                    child: Text('${index + 1}', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: DesignTokens.weightBold)),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(product.name, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: DesignTokens.weightSemiBold)),
                        Text('SKU: ${product.sku}', style: Theme.of(context).textTheme.bodySmall),
                      ],
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text('${product.quantitySold} sold', style: Theme.of(context).textTheme.labelLarge?.copyWith(color: Theme.of(context).colorScheme.primary)),
                      Text(formatter.format(product.revenue), style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: DesignTokens.weightBold)),
                    ],
                  ),
                ],
              ),
            );
          },
        );
      },
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (_, __) => Center(child: Text('Error')),
    );
  }
}

class _PaymentsReport extends ConsumerWidget {
  final DateTime startDate;
  final DateTime endDate;

  const _PaymentsReport({required this.startDate, required this.endDate});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final formatter = ref.watch(currencyFormatterProvider);
    final paymentsAsync = ref.watch(orderRepositoryProvider.select((r) => r.getSalesByPaymentMethod(startDate, endDate)));

    return paymentsAsync.when(
      data: (payments) {
        if (payments.isEmpty) {
          return Center(child: Text('No payment data'));
        }
        return ListView.builder(
          padding: const EdgeInsets.all(DesignTokens.space4),
          itemCount: payments.length,
          itemBuilder: (context, index) {
            final entry = payments.entries.elementAt(index);
            return PabiliCard.filled(
              padding: const EdgeInsets.all(DesignTokens.space3),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(entry.key.toUpperCase(), style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: DesignTokens.weightSemiBold)),
                  Text(formatter.format(entry.value), style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: DesignTokens.weightBold)),
                ],
              ),
            );
          },
        );
      },
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (_, __) => Center(child: Text('Error')),
    );
  }
}

class _HourlyReport extends ConsumerWidget {
  final DateTime date;

  const _HourlyReport({required this.date});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final formatter = ref.watch(currencyFormatterProvider);
    final hourlyAsync = ref.watch(orderRepositoryProvider.select((r) => r.getHourlySales(date)));

    return hourlyAsync.when(
      data: (hourly) {
        if (hourly.isEmpty) {
          return Center(child: Text('No sales for ${DateFormat('MMM d, y').format(date)}'));
        }
        return ListView.builder(
          padding: const EdgeInsets.all(DesignTokens.space4),
          itemCount: hourly.length,
          itemBuilder: (context, index) {
            final h = hourly[index];
            return PabiliCard.filled(
              padding: const EdgeInsets.all(DesignTokens.space3),
              child: Row(
                children: [
                  SizedBox(
                    width: 60,
                    child: Text('${h.hour.toString().padLeft(2, '0')}:00', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: DesignTokens.weightBold)),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('${h.orderCount} orders', style: Theme.of(context).textTheme.bodyMedium),
                        const SizedBox(height: 4),
                        LinearProgressIndicator(
                          value: h.totalSales / (hourly.map((e) => e.totalSales).reduce((a, b) => a > b ? a : b)),
                          backgroundColor: Theme.of(context).colorScheme.surfaceContainerHighest,
                          valueColor: AlwaysStoppedAnimation(Theme.of(context).colorScheme.primary),
                        ),
                      ],
                    ),
                  ),
                  Text(formatter.format(h.totalSales), style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: DesignTokens.weightBold)),
                ],
              ),
            );
          },
        );
      },
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (_, __) => Center(child: Text('Error')),
    );
  }
}

class _StatCard extends StatelessWidget {
  final String title;
  final String value;
  final IconData icon;
  final Color color;

  const _StatCard({required this.title, required this.value, required this.icon, required this.color});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: DesignTokens.space3),
      child: PabiliCard.elevated(
        padding: const EdgeInsets.all(DesignTokens.space4),
        child: Row(
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(DesignTokens.radiusMd),
              ),
              child: Icon(icon, size: 28, color: color),
            ),
            const SizedBox(width: DesignTokens.space4),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: theme.textTheme.labelLarge?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
                  const SizedBox(height: DesignTokens.space1),
                  Text(value, style: theme.textTheme.headlineSmall?.copyWith(fontWeight: DesignTokens.weightBold, fontFamily: DesignTokens.fontFamilyMono)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}