import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../presentation/design_system/components/pabili_card.dart';
import '../../../../presentation/design_system/components/pabili_button.dart';
import '../../../../presentation/design_system/components/pabili_input.dart';
import '../../../../di/providers.dart';
import '../../checkout/screens/checkout_screen.dart';
import '../../products/screens/products_screen.dart';

class CartScreen extends ConsumerWidget {
  const CartScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final formatter = ref.watch(currencyFormatterProvider);
    final cart = ref.watch(cartProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text('Cart (${cart.itemCount})'),
        actions: [
          if (cart.items.isNotEmpty)
            IconButton(
              icon: const Icon(Icons.delete_sweep),
              onPressed: () => _showClearCartDialog(context, ref),
              tooltip: 'Clear cart',
            ),
        ],
      ),
      body: Column(
        children: [
          // Product Search Bar
          Container(
            padding: const EdgeInsets.all(DesignTokens.space4),
            decoration: BoxDecoration(
              color: colorScheme.surface,
              border: Border(bottom: BorderSide(color: colorScheme.outlineVariant)),
            ),
            child: PabiliSearchField(
              hint: 'Scan barcode or search products...',
              autofocus: true,
              onChanged: (query) => _searchProducts(context, ref, query),
              onSearch: () => context.push('/products'),
            ),
          ),

          // Cart Items
          Expanded(
            child: cart.items.isEmpty
                ? _buildEmptyCart(context)
                : ListView.builder(
                    padding: const EdgeInsets.all(DesignTokens.space4),
                    itemCount: cart.items.length,
                    itemBuilder: (context, index) {
                      final item = cart.items[index];
                      return CartItemCard(
                        name: item.name,
                        variant: item.variantName,
                        quantity: item.quantity,
                        unitPrice: item.unitPrice,
                        totalPrice: item.lineTotal,
                        imageUrl: item.imageUrl,
                        onIncrement: () => ref.read(cartProvider.notifier).updateQuantity(item.productId, item.variantId, item.quantity + 1),
                        onDecrement: () => ref.read(cartProvider.notifier).updateQuantity(item.productId, item.variantId, item.quantity - 1),
                        onRemove: () => ref.read(cartProvider.notifier).removeItem(item.productId, item.variantId),
                      );
                    },
                  ),
          ),

          // Cart Summary
          if (cart.items.isNotEmpty) _buildCartSummary(context, ref, formatter, cart),
        ],
      ),
      floatingActionButton: cart.items.isEmpty
          ? FloatingActionButton.extended(
              onPressed: () => context.push('/products'),
              icon: const Icon(Icons.add_shopping_cart),
              label: const Text('Add Products'),
            )
          : null,
    );
  }

  Widget _buildEmptyCart(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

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
                color: colorScheme.primaryContainer,
                borderRadius: BorderRadius.circular(DesignTokens.radiusXl),
              ),
              child: Icon(
                Icons.shopping_cart_outlined,
                size: 60,
                color: colorScheme.primary,
              ),
            ),
            const SizedBox(height: DesignTokens.space4),
            Text(
              'Cart is Empty',
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: DesignTokens.weightBold,
              ),
            ),
            const SizedBox(height: DesignTokens.space2),
            Text(
              'Scan a barcode or search for products to start selling',
              style: theme.textTheme.bodyLarge?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: DesignTokens.space6),
            PabiliButton.primary(
              label: 'Browse Products',
              icon: Icons.inventory_2,
              isFullWidth: true,
              size: ButtonSize.lg,
              onPressed: () => context.push('/products'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCartSummary(BuildContext context, WidgetRef ref, CurrencyFormatter formatter, CartState cart) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Container(
      padding: const EdgeInsets.all(DesignTokens.space4),
      decoration: BoxDecoration(
        color: colorScheme.surface,
        border: Border(top: BorderSide(color: colorScheme.outlineVariant)),
        boxShadow: DesignTokens.shadowMd,
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _SummaryRow(label: 'Subtotal', value: formatter.format(cart.subtotal)),
            if (cart.discount > 0)
              _SummaryRow(label: 'Discount', value: '-${formatter.format(cart.discount)}', valueColor: DesignTokens.success),
            _SummaryRow(label: 'Tax (${(AppConstants.defaultTaxRate * 100).toInt()}%)', value: formatter.format(cart.tax)),
            const Divider(height: DesignTokens.space3),
            _SummaryRow(
              label: 'Total',
              value: formatter.format(cart.total),
              isTotal: true,
            ),
            const SizedBox(height: DesignTokens.space4),
            Row(
              children: [
                Expanded(
                  child: PabiliButton.outline(
                    label: 'Hold',
                    icon: Icons.pause,
                    isFullWidth: true,
                    onPressed: () => _holdCart(ref),
                  ),
                ),
                const SizedBox(width: DesignTokens.space3),
                Expanded(
                  child: PabiliButton.primary(
                    label: 'Checkout',
                    icon: Icons.payment,
                    isFullWidth: true,
                    size: ButtonSize.lg,
                    onPressed: () => context.push('/cart/checkout'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  void _searchProducts(BuildContext context, WidgetRef ref, String query) {
    if (query.length >= 3) {
      ref.read(productSearchProvider(query).future).then((products) {
        if (products.isNotEmpty) {
          // Add first match to cart
          final product = products.first;
          ref.read(cartProvider.notifier).addItem(CartItem(
            productId: product.id.toString(),
            name: product.name,
            quantity: 1,
            unitPrice: product.price,
            taxRate: product.taxRate,
            imageUrl: product.imageUrl,
          ));
        }
      });
    }
  }

  void _showClearCartDialog(BuildContext context, WidgetRef ref) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Clear Cart?'),
        content: const Text('This will remove all items from the cart.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          TextButton(
            onPressed: () {
              ref.read(cartProvider.notifier).clear();
              Navigator.pop(context);
            },
            child: const Text('Clear'),
          ),
        ],
      ),
    );
  }

  void _holdCart(WidgetRef ref) {
    // Save cart to hold - implement later
    ScaffoldMessenger.of(ref.context).showSnackBar(
      const SnackBar(content: Text('Cart held')),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  final String label;
  final String value;
  final Color? valueColor;
  final bool isTotal;

  const _SummaryRow({
    required this.label,
    required this.value,
    this.valueColor,
    this.isTotal = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: DesignTokens.space1),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: theme.textTheme.bodyMedium?.copyWith(
              fontWeight: isTotal ? DesignTokens.weightSemiBold : DesignTokens.weightRegular,
              fontSize: isTotal ? DesignTokens.sizeBodyLarge : null,
            ),
          ),
          Text(
            value,
            style: theme.textTheme.bodyMedium?.copyWith(
              fontWeight: isTotal ? DesignTokens.weightBold : DesignTokens.weightSemiBold,
              fontSize: isTotal ? DesignTokens.sizeBodyLarge : null,
              color: valueColor,
              fontFamily: DesignTokens.fontFamilyMono,
            ),
          ),
        ],
      ),
    );
  }
}