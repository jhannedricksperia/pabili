import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart'
import 'package:go_router/go_router.dart'
import '../../../../core/constants/app_constants.dart';
import '../../../../presentation/design_system/components/pabili_button.dart';
import '../../../../presentation/design_system/components/pabili_card.dart';
import '../../../../di/providers.dart';

class PinScreen extends ConsumerStatefulWidget {
  const PinScreen({super.key});

  @override
  ConsumerState<PinScreen> createState() => _PinScreenState();
}

class _PinScreenState extends ConsumerState<PinScreen> {
  final List<String> _pinDigits = [];
  String? _error;
  bool _isLoading = false;

  void _onDigitPressed(String digit) {
    if (_pinDigits.length >= 4) return;
    setState(() {
      _pinDigits.add(digit);
      _error = null;
    });
    if (_pinDigits.length == 4) {
      _verifyPin();
    }
  }

  void _onBackspace() {
    if (_pinDigits.isNotEmpty) {
      setState(() {
        _pinDigits.removeLast();
        _error = null;
      });
    }
  }

  Future<void> _verifyPin() async {
    setState(() => _isLoading = true);
    try {
      final pin = _pinDigits.join();
      final authRepo = ref.read(authRepositoryProvider);
      final user = await authRepo.verifyPin(pin);

      if (user != null && mounted) {
        await authRepo.setCurrentUser(user);
        context.go('/dashboard');
      } else if (mounted) {
        setState(() {
          _error = 'Invalid PIN';
          _pinDigits.clear();
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = 'Error: ${e.toString()}';
          _pinDigits.clear();
          _isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(DesignTokens.space6),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                // Logo
                Container(
                  width: 100,
                  height: 100,
                  decoration: BoxDecoration(
                    color: colorScheme.primary,
                    borderRadius: BorderRadius.circular(DesignTokens.radiusXl),
                  ),
                  child: const Icon(Icons.lock, size: 50, color: Colors.white),
                ),
                const SizedBox(height: DesignTokens.space4),
                Text(
                  AppConstants.appName,
                  style: theme.textTheme.displaySmall?.copyWith(
                    fontWeight: DesignTokens.weightBold,
                  ),
                ),
                const SizedBox(height: DesignTokens.space1),
                Text(
                  'Enter PIN to continue',
                  style: theme.textTheme.bodyLarge?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: DesignTokens.space8),

                // PIN Dots
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: List.generate(4, (index) {
                    final isFilled = index < _pinDigits.length;
                    return Container(
                      margin: const EdgeInsets.symmetric(horizontal: DesignTokens.space2),
                      width: 20,
                      height: 20,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: isFilled ? colorScheme.primary : colorScheme.outlineVariant,
                        border: Border.all(
                          color: isFilled ? colorScheme.primary : colorScheme.outline,
                          width: 2,
                        ),
                      ),
                    );
                  }),
                ),

                if (_error != null) ...[
                  const SizedBox(height: DesignTokens.space4),
                  Text(
                    _error!,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: colorScheme.error,
                    ),
                  ),
                ],

                const SizedBox(height: DesignTokens.space8),

                // Number Pad
                Column(
                  children: [
                    for (final row in [
                      ['1', '2', '3'],
                      ['4', '5', '6'],
                      ['7', '8', '9'],
                      ['', '0', '⌫'],
                    ])
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: row.map((key) {
                          if (key.isEmpty) {
                            return const SizedBox(width: 80, height: 80);
                          }
                          return Padding(
                            padding: const EdgeInsets.all(DesignTokens.space2),
                            child: PabiliButton(
                              label: key,
                              size: ButtonSize.xl,
                              variant: key == '⌫' ? ButtonVariant.outline : ButtonVariant.secondary,
                              onPressed: key == '⌫' ? _onBackspace : () => _onDigitPressed(key),
                              isLoading: _isLoading && key != '⌫',
                            ),
                          );
                        }).toList(),
                      ),
                  ],
                ),

                const SizedBox(height: DesignTokens.space6),

                TextButton(
                  onPressed: () => context.go('/login'),
                  child: const Text('Use email/password instead'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}