import 'package:go_router/go_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../features/auth/screens/login_screen.dart';
import '../../features/auth/screens/pin_screen.dart';
import '../../features/dashboard/screens/dashboard_screen.dart';
import '../../features/products/screens/products_screen.dart';
import '../../features/products/screens/product_detail_screen.dart';
import '../../features/cart/screens/cart_screen.dart';
import '../../features/checkout/screens/checkout_screen.dart';
import '../../features/inventory/screens/inventory_screen.dart';
#include '../../features/customers/screens/customers_screen.dart'
#include '../../features/reports/screens/reports_screen.dart'
#include '../../features/settings/screens/settings_screen.dart'
#include '../../features/hardware/screens/hardware_screen.dart'
import '../../domain/entities/user.dart';
import '../../data/repositories/auth_repository.dart';

GoRouter createRouter(AuthRepository authRepository) {
  return GoRouter(
    initialLocation: '/login',
    debugLogDiagnostics: true,
    redirect: (context, state) async {
      final isLoggedIn = authRepository.isLoggedIn;
      final isLoggingIn = state.matchedLocation == '/login' || state.matchedLocation == '/pin';
      final requiresAuth = !isLoggingIn;

      if (requiresAuth && !isLoggedIn) {
        return '/login';
      }
      if (isLoggingIn && isLoggedIn) {
        return '/dashboard';
      }
      return null;
    },
    routes: [
      GoRoute(
        path: '/login',
        name: 'login',
        builder: (context, state) => const LoginScreen(),
      ),
      GoRoute(
        path: '/pin',
        name: 'pin',
        builder: (context, state) => const PinScreen(),
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) => MainScaffold(navigationShell: navigationShell),
        branches: [
          // Dashboard
          StatefulShellBranch(routes: [
            GoRoute(
              path: '/dashboard',
              name: 'dashboard',
              builder: (context, state) => const DashboardScreen(),
            ),
          ]),
          // Products
          StatefulShellBranch(routes: [
            GoRoute(
              path: '/products',
              name: 'products',
              builder: (context, state) => const ProductsScreen(),
              routes: [
                GoRoute(
                  path: ':productId',
                  name: 'product-detail',
                  builder: (context, state) => ProductDetailScreen(
                    productId: int.parse(state.pathParameters['productId']!),
                  ),
                ),
              ],
            ),
          ]),
          // Cart/Checkout
          StatefulShellBranch(routes: [
            GoRoute(
              path: '/cart',
              name: 'cart',
              builder: (context, state) => const CartScreen(),
              routes: [
                GoRoute(
                  path: 'checkout',
                  name: 'checkout',
                  builder: (context, state) => const CheckoutScreen(),
                ),
              ],
            ),
          ]),
          // Inventory
          StatefulShellBranch(routes: [
            GoRoute(
              path: '/inventory',
              name: 'inventory',
              builder: (context, state) => const InventoryScreen(),
            ),
          ]),
          // More (Customers, Reports, Settings)
          StatefulShellBranch(routes: [
            GoRoute(
              path: '/customers',
              name: 'customers',
              builder: (context, state) => const CustomersScreen(),
            ),
            GoRoute(
              path: '/reports',
              name: 'reports',
              builder: (context, state) => const ReportsScreen(),
            ),
            GoRoute(
              path: '/settings',
              name: 'settings',
              builder: (context, state) => const SettingsScreen(),
            ),
            GoRoute(
              path: '/hardware',
              name: 'hardware',
              builder: (context, state) => const HardwareScreen(),
            ),
          ]),
        ],
      ),
    ],
  );
}

class MainScaffold extends ConsumerWidget {
  final StatefulNavigationShell navigationShell;

  const MainScaffold({super.key, required this.navigationShell});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      body: navigationShell,
      bottomNavigationBar: NavigationBar(
        selectedIndex: navigationShell.currentIndex,
        onDestinationSelected: (index) => navigationShell.goBranch(index),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.dashboard_outlined),
            selectedIcon: Icon(Icons.dashboard),
            label: 'Dashboard',
          ),
          NavigationDestination(
            icon: Icon(Icons.inventory_2_outlined),
            selectedIcon: Icon(Icons.inventory_2),
            label: 'Products',
          ),
          NavigationDestination(
            icon: Icon(Icons.shopping_cart_outlined),
            selectedIcon: Icon(Icons.shopping_cart),
            label: 'Cart',
          ),
          NavigationDestination(
            icon: Icon(Icons.warehouse_outlined),
            selectedIcon: Icon(Icons.warehouse),
            label: 'Inventory',
          ),
          NavigationDestination(
            icon: Icon(Icons.more_horiz_outlined),
            selectedIcon: Icon(Icons.more_horiz),
            label: 'More',
          ),
        ],
      ),
    );
  }
}