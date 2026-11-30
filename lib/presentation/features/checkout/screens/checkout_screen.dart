import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../presentation/design_system/components/pabili_card.dart';
import '../../../../presentation/design_system/components/pabili_button.dart';
import '../../../../presentation/design_system/components/pabili_input.dart';
import '../../../../di/providers.dart';
import '../../cart/screens/cart_screen.dart';

class CheckoutScreen extends ConsumerStatefulWidget {
  const CheckoutScreen({super.key});

  @override
  ConsumerState<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends ConsumerState<CheckoutScreen> {
  final _cashController = TextEditingController();
  String _selectedPaymentMethod = 'cash';
  bool _isProcessing = false;

  static const _paymentMethods = [
    ('cash', 'Cash', Icons.payments),
    ('card', 'Card', Icons.credit_card),
    ('gcash', 'GCash', Icons.phone_android),
    ('maya', 'Maya', Icons.account_balance_wallet),
    ('credit', 'Store Credit', Icons.card_giftcard),
  ];

  @override
  void dispose() {
    _cashController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final formatter = ref.watch(currencyFormatterProvider);
    final cart = ref.watch(cartProvider);

    if (cart.items.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: const Text('Checkout')),
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.shopping_cart_outlined, size: 64, color: Colors.grey),
              const SizedBox(height: 16),
              Text('Cart is empty', style: theme.textTheme.headlineSmall),
              const SizedBox(height: 16),
              PabiliButton.primary(
                label: 'Go to Cart',
                onPressed: () => context.push('/cart'),
              ),
            ],
          ),
        ),
      );
    }

    final total = cart.total;
    final cashAmount = double.tryParse(_cashController.text) ?? 0;
    final change = _selectedPaymentMethod == 'cash' ? cashAmount - total : 0;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Checkout'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => context.pop(),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(DesignTokens.space4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Order Summary
            PabiliCard.elevated(
              padding: const EdgeInsets.all(DesignTokens.space4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Order Summary', style: theme.textTheme.titleLarge?.copyWith(fontWeight: DesignTokens.weightBold)),
                  const SizedBox(height: DesignTokens.space3),
                  _SummaryRow(label: 'Subtotal', value: formatter.format(cart.subtotal)),
                  if (cart.discount > 0)
                    _SummaryRow(label: 'Discount', value: '-${formatter.format(cart.discount)}', valueColor: DesignTokens.success),
                  _SummaryRow(label: 'Tax', value: formatter.format(cart.tax)),
                  const Divider(height: DesignTokens.space3),
                  _SummaryRow(label: 'Total', value: formatter.format(total), isTotal: true),
                ],
              ),
            ),

            const SizedBox(height: DesignTokens.space4),

            // Payment Methods
            Text('Payment Method', style: theme.textTheme.titleLarge?.copyWith(fontWeight: DesignTokens.weightBold)),
            const SizedBox(height: DesignTokens.space3),
            Wrap(
              spacing: DesignTokens.space3,
              runSpacing: DesignTokens.space3,
              children: _paymentMethods.map((method) {
                final (value, label, icon) = method;
                final isSelected = _selectedPaymentMethod == value;
                return InkWell(
                  onTap: () => setState(() => _selectedPaymentMethod = value),
                  borderRadius: BorderRadius.circular(DesignTokens.radiusMd),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: DesignTokens.space4, vertical: DesignTokens.space3),
                    decoration: BoxDecoration(
                      border: Border.all(
                        color: isSelected ? colorScheme.primary : colorScheme.outlineVariant,
                        width: isSelected ? 2 : 1,
                      ),
                      borderRadius: BorderRadius.circular(DesignTokens.radiusMd),
                      color: isSelected ? colorScheme.primaryContainer : colorScheme.surface,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(icon, size: 20, color: isSelected ? colorScheme.primary : colorScheme.onSurfaceVariant),
                        const SizedBox(width: DesignTokens.space2),
                        Text(label, style: theme.textTheme.labelLarge?.copyWith(
                          color: isSelected ? colorScheme.primary : colorScheme.onSurface,
                          fontWeight: DesignTokens.weightSemiBold,
                        )),
                      ],
                    ),
                  ),
                );
              }).toList(),
            ),

            const SizedBox(height: DesignTokens.space4),

            // Cash Input (if cash selected)
            if (_selectedPaymentMethod == 'cash') ...[
              PabiliCard.elevated(
                padding: const EdgeInsets.all(DesignTokens.space4),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Cash Payment', style: theme.textTheme.titleMedium?.copyWith(fontWeight: DesignTokens.weightSemiBold)),
                    const SizedBox(height: DesignTokens.space3),
                    PabiliTextField.price(
                      controller: _cashController,
                      label: 'Cash Received',
                      hint: formatter.format(total),
                      autofocus: true,
                      textInputAction: TextInputAction.done,
                      onChanged: (_) => setState(() {}),
                    ),
                    const SizedBox(height: DesignTokens.space3),
                    _SummaryRow(
                      label: 'Change',
                      value: formatter.format(change),
                      isTotal: true,
                      valueColor: change >= 0 ? DesignTokens.success : DesignTokens.error,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: DesignTokens.space4),
            ],

            // Split Payment (placeholder)
            if (_selectedPaymentMethod == 'split') ...[
              PabiliCard.outlined(
                padding: const EdgeInsets.all(DesignTokens.space4),
                child: Column(
                  children: [
                    const Icon(Icons.split, size: 48, color: Colors.grey),
                    const SizedBox(height: DesignTokens.space2),
                    Text('Split Payment', style: theme.textTheme.titleMedium),
                    const SizedBox(height: DesignTokens.space1),
                    Text('Select multiple payment methods', style: theme.textTheme.bodyMedium?.copyWith(color: colorScheme.onSurfaceVariant)),
                    const SizedBox(height: DesignTokens.space3),
                    PabiliButton.outline(
                      label: 'Configure Split',
                      onPressed: () {},
                    ),
                  ],
                ),
              ),
              const SizedBox(height: DesignTokens.space4),
            ],

            // Customer Selection (placeholder)
            PabiliCard.outlined(
              padding: const EdgeInsets.all(DesignTokens.space4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Customer', style: theme.textTheme.titleMedium?.copyWith(fontWeight: DesignTokens.weightSemiBold)),
                  const SizedBox(height: DesignTokens.space2),
                  Row(
                    children: [
                      Expanded(
                        child: PabiliTextField.search(
                          hint: 'Search customer (optional)...',
                          prefixIcon: Icons.person_search,
                        ),
                      ),
                      const SizedBox(width: DesignTokens.space3),
                      PabiliButton.outline(
                        label: 'New Customer',
                        icon: Icons.person_add,
                        onPressed: () => context.push('/customers/new'),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            const SizedBox(height: DesignTokens.space4),

            // Notes
            PabiliTextField.multiline(
              label: 'Notes (optional)',
              hint: 'Add order notes...',
              maxLines: 2,
            ),

            const SizedBox(height: DesignTokens.space6),

            // Complete Button
            PabiliButton.primary(
              label: 'Complete Sale',
              icon: Icons.check_circle,
              isFullWidth: true,
              size: ButtonSize.xl,
              isLoading: _isProcessing,
              onPressed: _selectedPaymentMethod == 'cash' && change < 0
                  ? null
                  : () => _completeSale(context, ref, cart, total),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _completeSale(
    BuildContext context,
    WidgetRef ref,
    CartState cart,
    double total,
  ) async {
    setState(() => _isProcessing = true);

    try {
      final orderRepo = ref.read(orderRepositoryImplProvider);

      // Create order
      final orderNumber = ref.read(orderNumberGeneratorProvider).generate();

      final result = await orderRepo.createOrder(Order(
        id: 0,
        uuid: const Uuid().v4(),
        orderNumber: orderNumber,
        userId: ref.read(currentUserSyncProvider).value?.id,
        status: 'completed',
        subtotal: cart.subtotal,
        discountTotal: cart.discount,
        taxTotal: cart.tax,
        total: total,
        paidAmount: _selectedPaymentMethod == 'cash' ? (double.tryParse(_cashController.text) ?? total) : total,
        changeAmount: _selectedPaymentMethod == 'cash' ? (double.tryParse(_cashController.text) ?? total) - total : 0,
        paymentMethods: [PaymentMethod(
          method: _selectedPaymentMethod,
          amount: _selectedPaymentMethod == 'cash' ? (double.tryParse(_cashController.text) ?? total) : total,
        )],
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
        items: cart.items.map((item) => OrderItem(
          id: 0,
          uuid: const Uuid().v4(),
          orderId: 0,
          productId: int.parse(item.productId),
          variantId: item.variantId != null ? int.parse(item.variantId!) : null,
          quantity: item.quantity,
          unitPrice: item.unitPrice,
          discount: item.discount,
          taxRate: item.taxRate,
          total: item.lineTotal,
          createdAt: DateTime.now(),
        )).toList(),
      ));

      if (result.isSuccess && mounted) {
        ref.read(cartProvider.notifier).clear();
        context.go('/receipt/${result.value}');
      } else if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed: ${result.error}'), backgroundColor: Theme.of(context).colorScheme.error),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: ${e.toString()}'), backgroundColor: Theme.of(context).colorScheme.error),
        );
      }
    } finally {
      if (mounted) setState(() => _isProcessing = false);
    }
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