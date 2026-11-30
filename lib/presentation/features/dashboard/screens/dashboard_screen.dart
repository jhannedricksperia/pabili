import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../presentation/design_system/components/pabili_card.dart';
import '../../../../presentation/design_system/components/pabili_button.dart';
import '../../../../presentation/design_system/components/pabili_input.dart';
import '../../../../di/providers.dart';
import '../../cart/screens/cart_screen.dart';
import '../../products/screens/products_screen.dart';

class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final formatter = ref.watch(currencyFormatterProvider);
    final todayOrders = ref.watch(todayOrdersProvider);
    final lowStockProducts = ref.watch(lowStockProductsProvider);
    final syncStatus = ref.watch(syncStatusProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Dashboard'),
        actions: [
          IconButton(
            icon: const Icon(Icons.sync),
            onPressed: () => ref.read(syncServiceProvider).forceSync(),
            tooltip: 'Sync now',
          ),
          PopupMenuButton<String>(
            onSelected: (value) {
              switch (value) {
                case 'settings': context.push('/settings'); break;
                case 'hardware': context.push('/hardware'); break;
                case 'logout': ref.read(authRepositoryProvider).signOut(); break;
              }
            },
            itemBuilder: (context) => [
              const PopupMenuItem(value: 'settings', child: ListTile(leading: Icon(Icons.settings), title: Text('Settings'))),
              const PopupMenuItem(value: 'hardware', child: ListTile(leading: Icon(Icons.print), title: Text('Hardware'))),
              const PopupMenuItem(value: 'logout', child: ListTile(leading: Icon(Icons.logout), title: Text('Logout'))),
            ],
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () => ref.read(syncServiceProvider).forceSync(),
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(DesignTokens.space4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Sync status banner
              syncStatus.when(
                data: (status) => status.isSyncing || status.error != null
                    ? Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(DesignTokens.space3),
                        margin: const EdgeInsets.only(bottom: DesignTokens.space4),
                        decoration: BoxDecoration(
                          color: status.error != null
                              ? colorScheme.errorContainer
                              : colorScheme.primaryContainer,
                          borderRadius: BorderRadius.circular(DesignTokens.radiusMd),
                        ),
                        child: Row(
                          children: [
                            if (status.isSyncing)
                              const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            else
                              Icon(
                                status.error != null ? Icons.error : Icons.check_circle,
                                color: status.error != null ? colorScheme.error : colorScheme.primary,
                              ),
                            const SizedBox(width: DesignTokens.space3),
                            Expanded(
                              child: Text(
                                status.error ?? 'Syncing...',
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  color: status.error != null ? colorScheme.onErrorContainer : colorScheme.onPrimaryContainer,
                                ),
                              ),
                            ),
                            if (status.lastSync != null)
                              Text(
                                'Last: ${DateFormat.Hm().format(status.lastSync!)}',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: status.error != null ? colorScheme.onErrorContainer : colorScheme.onPrimaryContainer,
                                ),
                              ),
                          ],
                        ),
                      )
                    : const SizedBox.shrink(),
                loading: () => const SizedBox.shrink(),
                error: (_, __) => const SizedBox.shrink(),
              ),

              // Quick Stats
              Text('Today\'s Overview', style: theme.textTheme.titleLarge?.copyWith(fontWeight: DesignTokens.weightBold)),
              const SizedBox(height: DesignTokens.space3),
              todayOrders.when(
                data: (orders) {
                  final completed = orders.where((o) => o.status == 'completed').toList();
                  final totalSales = completed.fold(0.0, (sum, o) => sum + o.total);
                  final totalOrders = completed.length;
                  final avgOrder = totalOrders > 0 ? totalSales / totalOrders : 0.0;

                  return Row(
                    children: [
                      Expanded(child: StatCard(
                        title: 'Sales',
                        value: formatter.format(totalSales),
                        subtitle: '$totalOrders orders',
                        icon: Icons.attach_money,
                        iconColor: DesignTokens.success,
                      )),
                      const SizedBox(width: DesignTokens.space3),
                      Expanded(child: StatCard(
                        title: 'Avg Order',
                        value: formatter.format(avgOrder),
                        icon: Icons.trending_up,
                        iconColor: DesignTokens.info,
                      )),
                    ],
                  );
                },
                loading: () => Row(
                  children: [
                    Expanded(child: StatCard(title: 'Sales', value: '...', icon: Icons.attach_money, iconColor: DesignTokens.success)),
                    const SizedBox(width: DesignTokens.space3),
                    Expanded(child: StatCard(title: 'Avg Order', value: '...', icon: Icons.trending_up, iconColor: DesignTokens.info)),
                  ],
                ),
                error: (_, __) => Row(
                  children: [
                    Expanded(child: StatCard(title: 'Sales', value: 'Error', icon: Icons.attach_money, iconColor: DesignTokens.error)),
                    const SizedBox(width: DesignTokens.space3),
                    Expanded(child: StatCard(title: 'Avg Order', value: 'Error', icon: Icons.trending_up, iconColor: DesignTokens.error)),
                  ],
                ),
              ),

              const SizedBox(height: DesignTokens.space6),

              // Quick Actions
              Text('Quick Actions', style: theme.textTheme.titleLarge?.copyWith(fontWeight: DesignTokens.weightBold)),
              const SizedBox(height: DesignTokens.space3),
              GridView.count(
                crossAxisCount: 2,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                childAspectRatio: 1.3,
                crossAxisSpacing: DesignTokens.space3,
                mainAxisSpacing: DesignTokens.space3,
                children: [
                  _QuickActionCard(
                    icon: Icons.add_shopping_cart,
                    label: 'New Sale',
                    color: colorScheme.primary,
                    onTap: () => context.push('/cart'),
                  ),
                  _QuickActionCard(
                    icon: Icons.inventory,
                    label: 'Products',
                    color: DesignTokens.info,
                    onTap: () => context.push('/products'),
                  ),
                  _QuickActionCard(
                    icon: Icons.warehouse,
                    label: 'Inventory',
                    color: DesignTokens.warning,
                    onTap: () => context.push('/inventory'),
                  ),
                  _QuickActionCard(
                    icon: Icons.people,
                    label: 'Customers',
                    color: DesignTokens.secondary500,
                    onTap: () => context.push('/customers'),
                  ),
                ],
              ),

              const SizedBox(height: DesignTokens.space6),

              // Low Stock Alert
              lowStockProducts.when(
                data: (products) {
                  if (products.isEmpty) return const SizedBox.shrink();
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text('Low Stock Alert', style: theme.textTheme.titleLarge?.copyWith(fontWeight: DesignTokens.weightBold)),
                          TextButton(
                            onPressed: () => context.push('/inventory'),
                            child: const Text('View All'),
                          ),
                        ],
                      ),
                      const SizedBox(height: DesignTokens.space3),
                      SizedBox(
                        height: 200,
                        child: ListView.builder(
                          scrollDirection: Axis.horizontal,
                          itemCount: products.take(10).length,
                          itemBuilder: (context, index) {
                            final product = products[index];
                            return Container(
                              width: 200,
                              margin: const EdgeInsets.only(right: DesignTokens.space3),
                              child: PabiliCard.outlined(
                                padding: const EdgeInsets.all(DesignTokens.space3),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Container(
                                          width: 8,
                                          height: 8,
                                          decoration: BoxDecoration(
                                            color: DesignTokens.warning,
                                            shape: BoxShape.circle,
                                          ),
                                        ),
                                        const SizedBox(width: DesignTokens.space2),
                                        Expanded(
                                          child: Text(
                                            'Low Stock',
                                            style: theme.textTheme.labelSmall?.copyWith(
                                              color: DesignTokens.warning,
                                              fontWeight: DesignTokens.weightBold,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: DesignTokens.space2),
                                    Text(
                                      product.name,
                                      style: theme.textTheme.titleSmall?.copyWith(
                                        fontWeight: DesignTokens.weightSemiBold,
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    const SizedBox(height: DesignTokens.space1),
                                    Text(
                                      'Stock: ${product.stock ?? 0} / Min: ${product.minStock}',
                                      style: theme.textTheme.bodySmall?.copyWith(
                                        color: colorScheme.onSurfaceVariant,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ],
                  );
                },
                loading: () => const SizedBox.shrink(),
                error: (_, __) => const SizedBox.shrink(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _QuickActionCard extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  const _QuickActionCard({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(DesignTokens.radiusLg),
      child: PabiliCard.elevated(
        padding: const EdgeInsets.all(DesignTokens.space4),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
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
            const SizedBox(height: DesignTokens.space3),
            Text(
              label,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: DesignTokens.weightSemiBold,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}