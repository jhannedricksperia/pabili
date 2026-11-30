import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../presentation/design_system/components/pabili_card.dart';
import '../../../../presentation/design_system/components/pabili_button.dart';
import '../../../../presentation/design_system/components/pabili_input.dart';
import '../../../../di/providers.dart';

class CustomersScreen extends ConsumerWidget {
  const CustomersScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final customersAsync = ref.watch(customersStreamProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Customers'),
        actions: [
          IconButton(
            icon: const Icon(Icons.person_add),
            onPressed: () => _showAddCustomerDialog(context, ref),
            tooltip: 'Add Customer',
          ),
        ],
      ),
      body: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(DesignTokens.space4),
            decoration: BoxDecoration(
              color: theme.colorScheme.surface,
              border: Border(bottom: BorderSide(color: theme.colorScheme.outlineVariant)),
            ),
            child: PabiliSearchField(
              hint: 'Search customers...',
              onChanged: (query) {}, // Filter
            ),
          ),
          Expanded(
            child: customersAsync.when(
              data: (customers) {
                if (customers.isEmpty) {
                  return _buildEmptyState(context);
                }
                return ListView.builder(
                  padding: const EdgeInsets.all(DesignTokens.space4),
                  itemCount: customers.length,
                  itemBuilder: (context, index) {
                    final customer = customers[index];
                    return _CustomerTile(customer: customer);
                  },
                );
              },
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (_, __) => Center(child: Text('Error loading customers')),
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _showAddCustomerDialog(context, ref),
        child: const Icon(Icons.person_add),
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
                Icons.people_outline,
                size: 60,
                color: theme.colorScheme.primary,
              ),
            ),
            const SizedBox(height: DesignTokens.space4),
            Text('No Customers Yet', style: theme.textTheme.headlineSmall?.copyWith(fontWeight: DesignTokens.weightBold)),
            const SizedBox(height: DesignTokens.space2),
            Text('Add customers to track loyalty and credit', style: theme.textTheme.bodyLarge?.copyWith(color: theme.colorScheme.onSurfaceVariant), textAlign: TextAlign.center),
            const SizedBox(height: DesignTokens.space6),
            PabiliButton.primary(label: 'Add Customer', icon: Icons.person_add, onPressed: () => _showAddCustomerDialog(context, ref)),
          ],
        ),
      ),
    );
  }

  void _showAddCustomerDialog(BuildContext context, WidgetRef ref) {
    showDialog(
      context: context,
      builder: (context) => _AddCustomerDialog(),
    );
  }
}

class _CustomerTile extends StatelessWidget {
  final Customer customer;

  const _CustomerTile({required this.customer});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return PabiliCard.elevated(
      padding: const EdgeInsets.all(DesignTokens.space3),
      onTap: () {},
      child: Row(
        children: [
          CircleAvatar(
            radius: 24,
            backgroundColor: customer.tierColor.withValues(alpha: 0.2),
            child: Text(
              customer.name.isNotEmpty ? customer.name[0].toUpperCase() : '?',
              style: TextStyle(color: customer.tierColor, fontWeight: DesignTokens.weightBold),
            ),
          ),
          const SizedBox(width: DesignTokens.space3),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(customer.name, style: theme.textTheme.titleMedium?.copyWith(fontWeight: DesignTokens.weightSemiBold)),
                    const SizedBox(width: DesignTokens.space2),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: DesignTokens.space2, vertical: DesignTokens.space1),
                      decoration: BoxDecoration(
                        color: customer.tierColor.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(DesignTokens.radiusFull),
                      ),
                      child: Text(
                        customer.displayTier,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: customer.tierColor,
                          fontWeight: DesignTokens.weightBold,
                        ),
                      ),
                    ),
                  ],
                ),
                if (customer.phone != null) ...[
                  const SizedBox(height: DesignTokens.space1),
                  Text(customer.phone!, style: theme.textTheme.bodySmall?.copyWith(color: colorScheme.onSurfaceVariant)),
                ],
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '${customer.loyaltyPoints} pts',
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: DesignTokens.weightBold,
                  color: DesignTokens.secondary500,
                ),
              ),
              if (customer.hasCredit) ...[
                const SizedBox(height: DesignTokens.space1),
                Text(
                  '₱${customer.balance.toStringAsFixed(2)} / ₱${customer.creditLimit.toStringAsFixed(2)}',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: customer.isOverCreditLimit ? DesignTokens.error : colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _AddCustomerDialog extends ConsumerStatefulWidget {
  @override
  ConsumerState<_AddCustomerDialog> createState() => _AddCustomerDialogState();
}

class _AddCustomerDialogState extends ConsumerState<_AddCustomerDialog> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _emailController = TextEditingController();

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _emailController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Add Customer'),
      content: SizedBox(
        width: 400,
        child: Form(
          key: _formKey,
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
                controller: _phoneController,
                label: 'Phone',
                keyboardType: TextInputType.phone,
              ),
              const SizedBox(height: DesignTokens.space3),
              PabiliTextField.email(
                controller: _emailController,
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
    Navigator.pop(context);
  }
}