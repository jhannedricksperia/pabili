import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../presentation/design_system/components/pabili_card.dart';
import '../../../../presentation/design_system/components/pabili_button.dart';
import '../../../../presentation/design_system/components/pabili_input.dart';
import '../../../../di/providers.dart';
import 'product_detail_screen.dart';

class ProductsScreen extends ConsumerWidget {
  const ProductsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final productsAsync = ref.watch(productsStreamProvider);
    final categoriesAsync = ref.watch(categoriesStreamProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Products'),
        actions: [
          IconButton(
            icon: const Icon(Icons.add),
            onPressed: () => _showAddProductDialog(context, ref),
            tooltip: 'Add Product',
          ),
          IconButton(
            icon: const Icon(Icons.category),
            onPressed: () => _showCategoriesDialog(context, ref),
            tooltip: 'Categories',
          ),
        ],
      ),
      body: Column(
        children: [
          // Search Bar
          Container(
            padding: const EdgeInsets.all(DesignTokens.space4),
            decoration: BoxDecoration(
              color: theme.colorScheme.surface,
              border: Border(bottom: BorderSide(color: theme.colorScheme.outlineVariant)),
            ),
            child: PabiliSearchField(
              hint: 'Search products...',
              onChanged: (query) {}, // Would filter stream
            ),
          ),

          // Category Filter
          categoriesAsync.when(
            data: (categories) => SizedBox(
              height: 50,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: DesignTokens.space4),
                children: [
                  _CategoryChip(label: 'All', isSelected: true, onTap: () {}),
                  const SizedBox(width: DesignTokens.space2),
                  ...categories.map((cat) => Padding(
                    padding: const EdgeInsets.only(right: DesignTokens.space2),
                    child: _CategoryChip(label: cat.name, isSelected: false, onTap: () {}),
                  )),
                ],
              ),
            ),
            loading: () => const SizedBox(height: 50),
            error: (_, __) => const SizedBox(height: 50),
          ),

          // Products Grid/List
          Expanded(
            child: productsAsync.when(
              data: (products) {
                if (products.isEmpty) {
                  return _buildEmptyState(context);
                }
                return GridView.builder(
                  padding: const EdgeInsets.all(DesignTokens.space4),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    childAspectRatio: 0.75,
                    crossAxisSpacing: DesignTokens.space3,
                    mainAxisSpacing: DesignTokens.space3,
                  ),
                  itemCount: products.length,
                  itemBuilder: (context, index) {
                    final product = products[index];
                    return ProductCard(
                      name: product.name,
                      sku: product.sku,
                      barcode: product.barcode,
                      price: product.price,
                      stock: product.trackStock ? 10 : null, // Would come from stock level
                      imageUrl: product.imageUrl,
                      category: 'General',
                      onTap: () => context.push('/products/${product.id}'),
                    );
                  },
                );
              },
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (error, _) => Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.error, size: 64, color: Colors.red),
                    const SizedBox(height: 16),
                    Text('Error loading products'),
                    const SizedBox(height: 16),
                    PabiliButton.primary(
                      label: 'Retry',
                      onPressed: () => ref.invalidate(productsStreamProvider),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _showAddProductDialog(context, ref),
        child: const Icon(Icons.add),
      ),
    );
  }

  Widget _buildEmptyState(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(DesignTokens.space6),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 120,
              height: 120,
              decoration: BoxDecoration(
                color: theme.colorScheme.primaryContainer,
                borderRadius: BorderRadius.circular(DesignTokens.radiusXl),
              ),
              child: Icon(
                Icons.inventory_2_outlined,
                size: 60,
                color: theme.colorScheme.primary,
              ),
            ),
            const SizedBox(height: DesignTokens.space4),
            Text(
              'No Products Yet',
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: DesignTokens.weightBold,
              ),
            ),
            const SizedBox(height: DesignTokens.space2),
            Text(
              'Add your first product to start selling',
              style: theme.textTheme.bodyLarge?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: DesignTokens.space6),
            PabiliButton.primary(
              label: 'Add Product',
              icon: Icons.add,
              onPressed: () => _showAddProductDialog(context, ref),
            ),
          ],
        ),
      ),
    );
  }

  void _showAddProductDialog(BuildContext context, WidgetRef ref) {
    showDialog(
      context: context,
      builder: (context) => _AddProductDialog(),
    );
  }

  void _showCategoriesDialog(BuildContext context, WidgetRef ref) {
    showDialog(
      context: context,
      builder: (context) => _CategoriesDialog(),
    );
  }
}

class _CategoryChip extends StatelessWidget {
  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  const _CategoryChip({
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return FilterChip(
      label: Text(label),
      selected: isSelected,
      onSelected: (_) => onTap(),
      selectedColor: theme.colorScheme.primaryContainer,
      labelStyle: TextStyle(
        color: isSelected ? theme.colorScheme.primary : theme.colorScheme.onSurfaceVariant,
        fontWeight: isSelected ? DesignTokens.weightSemiBold : DesignTokens.weightMedium,
      ),
    );
  }
}

class _AddProductDialog extends ConsumerStatefulWidget {
  @override
  ConsumerState<_AddProductDialog> createState() => _AddProductDialogState();
}

class _AddProductDialogState extends ConsumerState<_AddProductDialog> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _skuController = TextEditingController();
  final _barcodeController = TextEditingController();
  final _priceController = TextEditingController();
  final _costController = TextEditingController();
  String? _selectedCategory;

  @override
  void dispose() {
    _nameController.dispose();
    _skuController.dispose();
    _barcodeController.dispose();
    _priceController.dispose();
    _costController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Add Product'),
      content: SizedBox(
        width: 400,
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                PabiliTextField(
                  controller: _nameController,
                  label: 'Name *',
                  validator: (v) => v?.isEmpty ?? true ? 'Required' : null,
                ),
                const SizedBox(height: DesignTokens.space3),
                PabiliTextField(
                  controller: _skuController,
                  label: 'SKU *',
                  validator: (v) => v?.isEmpty ?? true ? 'Required' : null,
                ),
                const SizedBox(height: DesignTokens.space3),
                PabiliTextField.barcode(
                  controller: _barcodeController,
                ),
                const SizedBox(height: DesignTokens.space3),
                PabiliTextField.price(
                  controller: _priceController,
                  label: 'Price *',
                  validator: (v) => v?.isEmpty ?? true ? 'Required' : null,
                ),
                const SizedBox(height: DesignTokens.space3),
                PabiliTextField.price(
                  controller: _costController,
                  label: 'Cost Price',
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        PabiliButton.primary(
          label: 'Save',
          onPressed: _saveProduct,
        ),
      ],
    );
  }

  void _saveProduct() {
    if (!_formKey.currentState!.validate()) return;
    // Save logic here
    Navigator.pop(context);
  }
}

class _CategoriesDialog extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Categories'),
      content: const SizedBox(
        width: 300,
        height: 400,
        child: Center(child: Text('Category management coming soon')),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Close')),
      ],
    );
  }
}