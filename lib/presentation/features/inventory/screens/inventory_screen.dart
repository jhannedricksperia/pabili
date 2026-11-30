import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../presentation/design_system/components/pabili_card.dart';
import '../../../../presentation/design_system/components/pabili_button.dart';
import '../../../../presentation/design_system/components/pabili_input.dart';
import '../../../../di/providers.dart';

class InventoryScreen extends ConsumerWidget {
  const InventoryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final stockLevelsAsync = ref.watch(stockLevelsStreamProvider);
    final lowStockAsync = ref.watch(lowStockProductsProvider);
    final reorderAsync = ref.watch(inventoryRepositoryProvider.select((r) => r.getReorderItems()));

    return Scaffold(
      appBar: AppBar(
        title: const Text('Inventory'),
        actions: [
          IconButton(
            icon: const Icon(Icons.add),
            onPressed: () => _showAdjustmentDialog(context, ref),
            tooltip: 'Stock Adjustment',
          ),
          IconButton(
            icon: const Icon(Icons.file_download),
            onPressed: () => _exportInventory(ref),
            tooltip: 'Export',
          ),
        ],
      ),
      body: DefaultTabController(
        length: 3,
        child: Column(
          children: [
            TabBar(
              tabs: const [
                Tab(text: 'Stock Levels'),
                Tab(text: 'Low Stock'),
                Tab(text: 'Reorder'),
              ],
            ),
            Expanded(
              child: TabBarView(
                children: [
                  _StockLevelsTab(stockLevelsAsync: stockLevelsAsync),
                  _LowStockTab(lowStockAsync: lowStockAsync),
                  _ReorderTab(reorderAsync: reorderAsync),
                ],
              ),
            ),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _showAdjustmentDialog(context, ref),
        child: const Icon(Icons.edit),
      ),
    );
  }

  void _showAdjustmentDialog(BuildContext context, WidgetRef ref) {
    showDialog(
      context: context,
      builder: (context) => _StockAdjustmentDialog(),
    );
  }

  void _exportInventory(WidgetRef ref) {
    // Export logic
  }
}

class _StockLevelsTab extends ConsumerWidget {
  final AsyncValue<Map<String, int>> stockLevelsAsync;

  const _StockLevelsTab({required this.stockLevelsAsync});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return stockLevelsAsync.when(
      data: (stockMap) {
        if (stockMap.isEmpty) {
          return _buildEmptyState(context);
        }
        return ListView.builder(
          padding: const EdgeInsets.all(DesignTokens.space4),
          itemCount: stockMap.length,
          itemBuilder: (context, index) {
            final entry = stockMap.entries.elementAt(index);
            return _StockLevelTile(productName: entry.key, quantity: entry.value);
          },
        );
      },
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (_, __) => _buildErrorState(context),
    );
  }

  Widget _buildEmptyState(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.inventory, size: 64, color: theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.5)),
          const SizedBox(height: 16),
          Text('No stock data', style: theme.textTheme.titleMedium),
        ],
      ),
    );
  }

  Widget _buildErrorState(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.error, size: 64, color: theme.colorScheme.error),
          const SizedBox(height: 16),
          Text('Error loading stock', style: theme.textTheme.titleMedium),
        ],
      ),
    );
  }
}

class _StockLevelTile extends StatelessWidget {
  final String productName;
  final int quantity;

  const _StockLevelTile({required this.productName, required this.quantity});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isLow = quantity <= 5;
    final isOut = quantity <= 0;

    return PabiliCard.filled(
      padding: const EdgeInsets.all(DesignTokens.space3),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  productName,
                  style: theme.textTheme.titleMedium?.copyWith(fontWeight: DesignTokens.weightSemiBold),
                ),
                const SizedBox(height: DesignTokens.space1),
                Row(
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: isOut ? DesignTokens.error : isLow ? DesignTokens.warning : DesignTokens.success,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: DesignTokens.space2),
                    Text(
                      isOut ? 'Out of Stock' : isLow ? 'Low Stock' : 'In Stock',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: isOut ? DesignTokens.error : isLow ? DesignTokens.warning : DesignTokens.success,
                        fontWeight: DesignTokens.weightMedium,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          Text(
            '$quantity',
            style: theme.textTheme.headlineSmall?.copyWith(
              fontWeight: DesignTokens.weightBold,
              fontFamily: DesignTokens.fontFamilyMono,
              color: isOut ? DesignTokens.error : isLow ? DesignTokens.warning : colorScheme.primary,
            ),
          ),
        ],
      ),
    );
  }
}

class _LowStockTab extends ConsumerWidget {
  final AsyncValue<List<Product>> lowStockAsync;

  const _LowStockTab({required this.lowStockAsync});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return lowStockAsync.when(
      data: (products) {
        if (products.isEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.check_circle, size: 64, color: DesignTokens.success),
                const SizedBox(height: 16),
                Text('All items in stock', style: Theme.of(context).textTheme.titleMedium),
              ],
            ),
          );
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
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(product.name, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: DesignTokens.weightSemiBold)),
                        Text('SKU: ${product.sku}', style: Theme.of(context).textTheme.bodySmall),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: DesignTokens.space3, vertical: DesignTokens.space1),
                    decoration: BoxDecoration(
                      color: DesignTokens.warningLight,
                      borderRadius: BorderRadius.circular(DesignTokens.radiusFull),
                    ),
                    child: Text(
                      '${product.stock ?? 0} left',
                      style: Theme.of(context).textTheme.labelLarge?.copyWith(
                        color: DesignTokens.warningDark,
                        fontWeight: DesignTokens.weightBold,
                      ),
                    ),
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

class _ReorderTab extends ConsumerWidget {
  final AsyncValue<List<ReorderItem>> reorderAsync;

  const _ReorderTab({required this.reorderAsync});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return reorderAsync.when(
      data: (items) {
        if (items.isEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.check_circle, size: 64, color: DesignTokens.success),
                const SizedBox(height: 16),
                Text('No reorders needed', style: Theme.of(context).textTheme.titleMedium),
              ],
            ),
          );
        }
        return ListView.builder(
          padding: const EdgeInsets.all(DesignTokens.space4),
          itemCount: items.length,
          itemBuilder: (context, index) {
            final item = items[index];
            return PabiliCard.elevated(
              padding: const EdgeInsets.all(DesignTokens.space4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(item.name, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: DesignTokens.weightSemiBold)),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: DesignTokens.space3, vertical: DesignTokens.space1),
                        decoration: BoxDecoration(
                          color: DesignTokens.errorLight,
                          borderRadius: BorderRadius.circular(DesignTokens.radiusFull),
                        ),
                        child: Text(
                          'Reorder ${item.shortage}',
                          style: Theme.of(context).textTheme.labelLarge?.copyWith(
                            color: DesignTokens.error,
                            fontWeight: DesignTokens.weightBold,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: DesignTokens.space2),
                  Row(
                    children: [
                      _InfoChip(label: 'Current', value: '${item.currentStock}', color: DesignTokens.error),
                      const SizedBox(width: DesignTokens.space3),
                      _InfoChip(label: 'Min', value: '${item.minStock}', color: DesignTokens.warning),
                      const SizedBox(width: DesignTokens.space3),
                      _InfoChip(label: 'Est. Cost', value: '₱${item.estimatedCost.toStringAsFixed(2)}', color: DesignTokens.info),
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

class _InfoChip extends StatelessWidget {
  final String label;
  final String value;
  final Color color;

  const _InfoChip({required this.label, required this.value, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: DesignTokens.space3, vertical: DesignTokens.space2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(DesignTokens.radiusMd),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Column(
        children: [
          Text(label, style: Theme.of(context).textTheme.labelSmall?.copyWith(color: color)),
          Text(value, style: Theme.of(context).textTheme.labelLarge?.copyWith(color: color, fontWeight: DesignTokens.weightBold)),
        ],
      ),
    );
  }
}

class _StockAdjustmentDialog extends ConsumerStatefulWidget {
  @override
  ConsumerState<_StockAdjustmentDialog> createState() => _StockAdjustmentDialogState();
}

class _StockAdjustmentDialogState extends ConsumerState<_StockAdjustmentDialog> {
  final _formKey = GlobalKey<FormState>();
  final _quantityController = TextEditingController();
  String _type = 'adjustment';
  String? _selectedProduct;

  @override
  void dispose() {
    _quantityController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Stock Adjustment'),
      content: SizedBox(
        width: 400,
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              PabiliTextField.search(
                label: 'Product *',
                hint: 'Search product...',
                onChanged: (v) => setState(() => _selectedProduct = v),
                validator: (v) => v?.isEmpty ?? true ? 'Required' : null,
              ),
              const SizedBox(height: DesignTokens.space3),
              DropdownButtonFormField<String>(
                value: _type,
                decoration: const InputDecoration(labelText: 'Type'),
                items: const [
                  DropdownMenuItem(value: 'adjustment', child: Text('Adjustment')),
                  DropdownMenuItem(value: 'in', child: Text('Stock In')),
                  DropdownMenuItem(value: 'out', child: Text('Stock Out')),
                  DropdownMenuItem(value: 'return', child: Text('Return')),
                ],
                onChanged: (v) => setState(() => _type = v!),
              ),
              const SizedBox(height: DesignTokens.space3),
              PabiliTextField.integer(
                controller: _quantityController,
                label: 'Quantity *',
                validator: (v) => v?.isEmpty ?? true ? 'Required' : null,
              ),
              const SizedBox(height: DesignTokens.space3),
              PabiliTextField(
                label: 'Reason',
                hint: 'Optional reason...',
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        PabiliButton.primary(label: 'Save', onPressed: _save),
      ],
    );
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    // Save logic
    Navigator.pop(context);
  }
}