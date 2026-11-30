import 'package:flutter/material.dart';
import '../../tokens/design_tokens.dart';

/// PABILI Button - Consistent button styling across the app
class PabiliButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final IconData? trailingIcon;
  final ButtonStyle? style;
  final ButtonVariant variant;
  final ButtonSize size;
  final bool isLoading;
  final bool isFullWidth;
  final EdgeInsetsGeometry? padding;
  final double? width;
  final double? height;
  final BorderRadius? borderRadius;

  const PabiliButton({
    super.key,
    required this.label,
    this.onPressed,
    this.icon,
    this.trailingIcon,
    this.style,
    this.variant = ButtonVariant.primary,
    this.size = ButtonSize.md,
    this.isLoading = false,
    this.isFullWidth = false,
    this.padding,
    this.width,
    this.height,
    this.borderRadius,
  });

  // Factory constructors for common variants
  const PabiliButton.primary({
    super.key,
    required this.label,
    this.onPressed,
    this.icon,
    this.trailingIcon,
    this.style,
    this.size = ButtonSize.md,
    this.isLoading = false,
    this.isFullWidth = false,
    this.padding,
    this.width,
    this.height,
    this.borderRadius,
  }) : variant = ButtonVariant.primary;

  const PabiliButton.secondary({
    super.key,
    required this.label,
    this.onPressed,
    this.icon,
    this.trailingIcon,
    this.style,
    this.size = ButtonSize.md,
    this.isLoading = false,
    this.isFullWidth = false,
    this.padding,
    this.width,
    this.height,
    this.borderRadius,
  }) : variant = ButtonVariant.secondary;

  const PabiliButton.outline({
    super.key,
    required this.label,
    this.onPressed,
    this.icon,
    this.trailingIcon,
    this.style,
    this.size = ButtonSize.md,
    this.isLoading = false,
    this.isFullWidth = false,
    this.padding,
    this.width,
    this.height,
    this.borderRadius,
  }) : variant = ButtonVariant.outline;

  const PabiliButton.ghost({
    super.key,
    required this.label,
    this.onPressed,
    this.icon,
    this.trailingIcon,
    this.style,
    this.size = ButtonSize.md,
    this.isLoading = false,
    this.isFullWidth = false,
    this.padding,
    this.width,
    this.height,
    this.borderRadius,
  }) : variant = ButtonVariant.ghost;

  const PabiliButton.destructive({
    super.key,
    required this.label,
    this.onPressed,
    this.icon,
    this.trailingIcon,
    this.style,
    this.size = ButtonSize.md,
    this.isLoading = false,
    this.isFullWidth = false,
    this.padding,
    this.width,
    this.height,
    this.borderRadius,
  }) : variant = ButtonVariant.destructive;

  const PabiliButton.success({
    super.key,
    required this.label,
    this.onPressed,
    this.icon,
    this.trailingIcon,
    this.style,
    this.size = ButtonSize.md,
    this.isLoading = false,
    this.isFullWidth = false,
    this.padding,
    this.width,
    this.height,
    this.borderRadius,
  }) : variant = ButtonVariant.success;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDisabled = onPressed == null || isLoading;

    final buttonStyle = _getButtonStyle(context, isDisabled);
    final effectiveStyle = style?.merge(buttonStyle) ?? buttonStyle;

    Widget child = _buildChild(context, isDisabled);

    if (isLoading) {
      child = SizedBox(
        width: _getIconSize(size),
        height: _getIconSize(size),
        child: CircularProgressIndicator(
          strokeWidth: 2,
          valueColor: AlwaysStoppedAnimation<Color>(
            _getLoadingColor(context),
          ),
        ),
      );
    }

    final button = switch (variant) {
      ButtonVariant.primary => FilledButton(
        onPressed: isDisabled ? null : onPressed,
        style: effectiveStyle,
        child: child,
      ),
      ButtonVariant.secondary => FilledButton.tonal(
        onPressed: isDisabled ? null : onPressed,
        style: effectiveStyle,
        child: child,
      ),
      ButtonVariant.outline => OutlinedButton(
        onPressed: isDisabled ? null : onPressed,
        style: effectiveStyle,
        child: child,
      ),
      ButtonVariant.ghost => TextButton(
        onPressed: isDisabled ? null : onPressed,
        style: effectiveStyle,
        child: child,
      ),
      ButtonVariant.destructive => FilledButton(
        onPressed: isDisabled ? null : onPressed,
        style: effectiveStyle.copyWith(
          backgroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.disabled)) {
              return colorScheme.errorContainer;
            }
            return colorScheme.error;
          }),
          foregroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.disabled)) {
              return colorScheme.onErrorContainer;
            }
            return colorScheme.onError;
          }),
        ),
        child: child,
      ),
      ButtonVariant.success => FilledButton(
        onPressed: isDisabled ? null : onPressed,
        style: effectiveStyle.copyWith(
          backgroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.disabled)) {
              return DesignTokens.successLight;
            }
            return DesignTokens.success;
          }),
          foregroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.disabled)) {
              return DesignTokens.successDark;
            }
            return Colors.white;
          }),
        ),
        child: child,
      ),
    };

    if (isFullWidth) {
      return SizedBox(
        width: double.infinity,
        height: height ?? _getHeight(size),
        child: button,
      );
    }

    if (width != null) {
      return SizedBox(
        width: width,
        height: height ?? _getHeight(size),
        child: button,
      );
    }

    return SizedBox(
      height: height ?? _getHeight(size),
      child: button,
    );
  }

  Widget _buildChild(BuildContext context, bool isDisabled) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final textStyle = _getTextStyle(context);
    final iconSize = _getIconSize(size);
    final gap = _getIconGap(size);

    final List<Widget> children = [];

    if (icon != null) {
      children.add(Icon(icon, size: iconSize));
      children.add(SizedBox(width: gap));
    }

    children.add(
      Text(
        label,
        style: textStyle.copyWith(
          color: isDisabled ? _getDisabledTextColor(context) : null,
        ),
      ),
    );

    if (trailingIcon != null) {
      children.add(SizedBox(width: gap));
      children.add(Icon(trailingIcon, size: iconSize));
    }

    return Row(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: children,
    );
  }

  ButtonStyle _getButtonStyle(BuildContext context, bool isDisabled) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final radius = borderRadius ?? BorderRadius.circular(DesignTokens.radiusMd);
    final horizontalPadding = padding?.horizontal ?? _getHorizontalPadding(size);
    final verticalPadding = padding?.vertical ?? _getVerticalPadding(size);

    return ButtonStyle(
      minimumSize: WidgetStateProperty.all(
        Size(DesignTokens.buttonMinWidth, _getHeight(size)),
      ),
      padding: WidgetStateProperty.all(
        EdgeInsets.symmetric(
          horizontal: horizontalPadding,
          vertical: verticalPadding,
        ),
      ),
      shape: WidgetStateProperty.all(
        RoundedRectangleBorder(borderRadius: radius),
      ),
      elevation: WidgetStateProperty.all(0),
      shadowColor: WidgetStateProperty.all(Colors.transparent),
      surfaceTintColor: WidgetStateProperty.all(Colors.transparent),
      overlayColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.pressed)) {
          return colorScheme.onSurface.withValues(alpha: 0.1);
        }
        if (states.contains(WidgetState.hovered)) {
          return colorScheme.onSurface.withValues(alpha: 0.05);
        }
        return null;
      }),
    );
  }

  TextStyle _getTextStyle(BuildContext context) {
    final theme = Theme.of(context);
    return switch (size) {
      ButtonSize.xs => theme.textTheme.labelSmall!,
      ButtonSize.sm => theme.textTheme.labelMedium!,
      ButtonSize.md => theme.textTheme.labelLarge!,
      ButtonSize.lg => theme.textTheme.titleMedium!,
      ButtonSize.xl => theme.textTheme.titleLarge!,
    }.copyWith(fontWeight: DesignTokens.weightSemiBold);
  }

  double _getHeight(ButtonSize size) => switch (size) {
    ButtonSize.xs => 28,
    ButtonSize.sm => DesignTokens.buttonHeightSm,
    ButtonSize.md => DesignTokens.buttonHeightMd,
    ButtonSize.lg => DesignTokens.buttonHeightLg,
    ButtonSize.xl => 60,
  };

  double _getIconSize(ButtonSize size) => switch (size) {
    ButtonSize.xs => 14,
    ButtonSize.sm => 16,
    ButtonSize.md => 20,
    ButtonSize.lg => 24,
    ButtonSize.xl => 28,
  };

  double _getIconGap(ButtonSize size) => switch (size) {
    ButtonSize.xs => 4,
    ButtonSize.sm => 6,
    ButtonSize.md => 8,
    ButtonSize.lg => 10,
    ButtonSize.xl => 12,
  };

  double _getHorizontalPadding(ButtonSize size) => switch (size) {
    ButtonSize.xs => 8,
    ButtonSize.sm => 12,
    ButtonSize.md => 16,
    ButtonSize.lg => 24,
    ButtonSize.xl => 32,
  };

  double _getVerticalPadding(ButtonSize size) => switch (size) {
    ButtonSize.xs => 4,
    ButtonSize.sm => 8,
    ButtonSize.md => 12,
    ButtonSize.lg => 14,
    ButtonSize.xl => 16,
  };

  Color _getLoadingColor(BuildContext context) {
    final theme = Theme.of(context);
    return switch (variant) {
      ButtonVariant.primary => theme.colorScheme.onPrimary,
      ButtonVariant.secondary => theme.colorScheme.onSecondaryContainer,
      ButtonVariant.outline => theme.colorScheme.primary,
      ButtonVariant.ghost => theme.colorScheme.primary,
      ButtonVariant.destructive => theme.colorScheme.onError,
      ButtonVariant.success => Colors.white,
    };
  }

  Color _getDisabledTextColor(BuildContext context) {
    final theme = Theme.of(context);
    return switch (variant) {
      ButtonVariant.primary => theme.colorScheme.onPrimary.withValues(alpha: 0.38),
      ButtonVariant.secondary => theme.colorScheme.onSecondaryContainer.withValues(alpha: 0.38),
      ButtonVariant.outline => theme.colorScheme.onSurface.withValues(alpha: 0.38),
      ButtonVariant.ghost => theme.colorScheme.onSurface.withValues(alpha: 0.38),
      ButtonVariant.destructive => theme.colorScheme.onError.withValues(alpha: 0.38),
      ButtonVariant.success => Colors.white.withValues(alpha: 0.38),
    };
  }
}

enum ButtonVariant {
  primary,
  secondary,
  outline,
  ghost,
  destructive,
  success,
}

enum ButtonSize {
  xs,
  sm,
  md,
  lg,
  xl,
}

/// Icon Button variant
class PabiliIconButton extends StatelessWidget {
  final VoidCallback? onPressed;
  final IconData icon;
  final String? tooltip;
  final ButtonVariant variant;
  final ButtonSize size;
  final bool isLoading;
  final Color? color;
  final Color? backgroundColor;

  const PabiliIconButton({
    super.key,
    required this.onPressed,
    required this.icon,
    this.tooltip,
    this.variant = ButtonVariant.ghost,
    this.size = ButtonSize.md,
    this.isLoading = false,
    this.color,
    this.backgroundColor,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDisabled = onPressed == null || isLoading;
    final iconSize = _getIconSize(size);
    final buttonSize = _getButtonSize(size);

    Widget child = isLoading
        ? SizedBox(
            width: iconSize,
            height: iconSize,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              valueColor: AlwaysStoppedAnimation<Color>(
                color ?? _getForegroundColor(context),
              ),
            ),
          )
        : Icon(icon, size: iconSize, color: color ?? _getForegroundColor(context));

    final button = IconButton(
      onPressed: isDisabled ? null : onPressed,
      icon: child,
      tooltip: tooltip,
      style: IconButton.styleFrom(
        foregroundColor: color ?? _getForegroundColor(context),
        backgroundColor: backgroundColor ?? _getBackgroundColor(context),
        disabledForegroundColor: _getDisabledForegroundColor(context),
        disabledBackgroundColor: _getDisabledBackgroundColor(context),
        padding: EdgeInsets.all(_getPadding(size)),
        minimumSize: Size(buttonSize, buttonSize),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(DesignTokens.radiusMd),
        ),
      ),
    );

    return button;
  }

  double _getIconSize(ButtonSize size) => switch (size) {
    ButtonSize.xs => 16,
    ButtonSize.sm => 20,
    ButtonSize.md => 24,
    ButtonSize.lg => 28,
    ButtonSize.xl => 32,
  };

  double _getButtonSize(ButtonSize size) => switch (size) {
    ButtonSize.xs => 32,
    ButtonSize.sm => 40,
    ButtonSize.md => 48,
    ButtonSize.lg => 56,
    ButtonSize.xl => 64,
  };

  double _getPadding(ButtonSize size) => switch (size) {
    ButtonSize.xs => 8,
    ButtonSize.sm => 10,
    ButtonSize.md => 12,
    ButtonSize.lg => 14,
    ButtonSize.xl => 16,
  };

  Color _getForegroundColor(BuildContext context) {
    final theme = Theme.of(context);
    return switch (variant) {
      ButtonVariant.primary => theme.colorScheme.onPrimary,
      ButtonVariant.secondary => theme.colorScheme.onSecondaryContainer,
      ButtonVariant.outline => theme.colorScheme.primary,
      ButtonVariant.ghost => theme.colorScheme.onSurfaceVariant,
      ButtonVariant.destructive => theme.colorScheme.error,
      ButtonVariant.success => DesignTokens.success,
    };
  }

  Color _getBackgroundColor(BuildContext context) {
    final theme = Theme.of(context);
    return switch (variant) {
      ButtonVariant.primary => theme.colorScheme.primary,
      ButtonVariant.secondary => theme.colorScheme.secondaryContainer,
      ButtonVariant.outline => Colors.transparent,
      ButtonVariant.ghost => Colors.transparent,
      ButtonVariant.destructive => theme.colorScheme.errorContainer,
      ButtonVariant.success => DesignTokens.successLight,
    };
  }

  Color _getDisabledForegroundColor(BuildContext context) {
    final theme = Theme.of(context);
    return theme.colorScheme.onSurface.withValues(alpha: 0.38);
  }

  Color _getDisabledBackgroundColor(BuildContext context) {
    final theme = Theme.of(context);
    return theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.5);
  }
}

/// Floating Action Button with PABILI styling
class PabiliFAB extends StatelessWidget {
  final VoidCallback? onPressed;
  final IconData icon;
  final String? label;
  final bool isExtended;
  final ButtonVariant variant;
  final bool isLoading;

  const PabiliFAB({
    super.key,
    required this.onPressed,
    required this.icon,
    this.label,
    this.isExtended = false,
    this.variant = ButtonVariant.primary,
    this.isLoading = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDisabled = onPressed == null || isLoading;

    Widget child = isLoading
        ? SizedBox(
            width: 24,
            height: 24,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              valueColor: AlwaysStoppedAnimation<Color>(
                colorScheme.onPrimary,
              ),
            ),
          )
        : isExtended
            ? Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(icon, size: 24),
                  const SizedBox(width: 8),
                  Text(label ?? '', style: theme.textTheme.labelLarge?.copyWith(
                    fontWeight: DesignTokens.weightSemiBold,
                    color: colorScheme.onPrimary,
                  )),
                ],
              )
            : Icon(icon, size: 28);

    return FloatingActionButton(
      onPressed: isDisabled ? null : onPressed,
      backgroundColor: _getBackgroundColor(context),
      foregroundColor: colorScheme.onPrimary,
      elevation: 4,
      focusElevation: 6,
      hoverElevation: 8,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(DesignTokens.radiusFull),
      ),
      extendedPadding: const EdgeInsets.symmetric(horizontal: 24),
      isExtended: isExtended,
      child: child,
    );
  }

  Color _getBackgroundColor(BuildContext context) {
    final theme = Theme.of(context);
    return switch (variant) {
      ButtonVariant.primary => theme.colorScheme.primary,
      ButtonVariant.secondary => theme.colorScheme.secondary,
      ButtonVariant.destructive => theme.colorScheme.error,
      ButtonVariant.success => DesignTokens.success,
      _ => theme.colorScheme.primary,
    };
  }
}