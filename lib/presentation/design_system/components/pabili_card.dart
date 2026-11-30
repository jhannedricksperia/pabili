import 'package:flutter/material.dart';
import '../../tokens/design_tokens.dart';

/// PABILI Card - Consistent card styling across the app
class PabiliCard extends StatelessWidget {
  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final Color? color;
  final List<BoxShadow>? shadows;
  final Border? border;
  final BorderRadius? borderRadius;
  final bool isSelected;
  final bool isDisabled;
  final Widget? header;
  final Widget? footer;
  final CrossAxisAlignment crossAxisAlignment;

  const PabiliCard({
    super.key,
    required this.child,
    this.onTap,
    this.padding,
    this.margin,
    this.color,
    this.shadows,
    this.border,
    this.borderRadius,
    this.isSelected = false,
    this.isDisabled = false,
    this.header,
    this.footer,
    this.crossAxisAlignment = CrossAxisAlignment.start,
  });

  const PabiliCard.elevated({
    super.key,
    required this.child,
    this.onTap,
    this.padding,
    this.margin,
    this.color,
    this.isSelected = false,
    this.isDisabled = false,
    this.header,
    this.footer,
    this.crossAxisAlignment = CrossAxisAlignment.start,
  })  : shadows = DesignTokens.shadowMd,
        border = null,
        borderRadius = BorderRadius.circular(DesignTokens.radiusLg);

  const PabiliCard.outlined({
    super.key,
    required this.child,
    this.onTap,
    this.padding,
    this.margin,
    this.color,
    this.isSelected = false,
    this.isDisabled = false,
    this.header,
    this.footer,
    this.crossAxisAlignment = CrossAxisAlignment.start,
  })  : shadows = null,
        border = Border.all(
          color: DesignTokens.neutral300,
          width: DesignTokens.dividerThickness,
        ),
        borderRadius = BorderRadius.circular(DesignTokens.radiusLg);

  const PabiliCard.filled({
    super.key,
    required this.child,
    this.onTap,
    this.padding,
    this.margin,
    this.color,
    this.isSelected = false,
    this.isDisabled = false,
    this.header,
    this.footer,
    this.crossAxisAlignment = CrossAxisAlignment.start,
  })  : shadows = null,
        border = null,
        borderRadius = BorderRadius.circular(DesignTokens.radiusLg);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    final effectiveColor = color ??
        (isSelected
            ? colorScheme.primaryContainer
            : (onTap != null ? colorScheme.surface : colorScheme.surfaceContainerHighest));

    final effectiveBorder = isSelected
        ? Border.all(color: colorScheme.primary, width: 2)
        : border;

    final effectiveShadows = isDisabled
        ? DesignTokens.shadowNone
        : (shadows ?? DesignTokens.shadowSm);

    final effectiveBorderRadius = borderRadius ?? BorderRadius.circular(DesignTokens.radiusLg);

    Widget cardContent = Container(
      decoration: BoxDecoration(
        color: effectiveColor,
        borderRadius: effectiveBorderRadius,
        border: effectiveBorder,
        boxShadow: effectiveShadows,
      ),
      margin: margin ?? const EdgeInsets.all(DesignTokens.space2),
      child: Column(
        crossAxisAlignment: crossAxisAlignment,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (header != null) _buildSection(header!, isHeader: true),
          Padding(
            padding: padding ?? const EdgeInsets.all(DesignTokens.space4),
            child: child,
          ),
          if (footer != null) _buildSection(footer!, isHeader: false),
        ],
      ),
    );

    if (onTap != null && !isDisabled) {
      return InkWell(
        onTap: onTap,
        borderRadius: effectiveBorderRadius,
        splashColor: colorScheme.primary.withValues(alpha: 0.1),
        highlightColor: colorScheme.primary.withValues(alpha: 0.05),
        child: cardContent,
      );
    }

    return cardContent;
  }

  Widget _buildSection(Widget widget, {required bool isHeader}) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(
        horizontal: DesignTokens.space4,
        vertical: DesignTokens.space3,
      ),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
        borderRadius: BorderRadius.vertical(
          top: isHeader ? DesignTokens.radiusLg : Radius.zero,
          bottom: isHeader ? Radius.zero : DesignTokens.radiusLg,
        ),
        border: Border(
          bottom: isHeader
              ? BorderSide(color: colorScheme.outlineVariant, width: 1)
              : BorderSide.none,
          top: !isHeader
              ? BorderSide(color: colorScheme.outlineVariant, width: 1)
              : BorderSide.none,
        ),
      ),
      child: widget,
    );
  }
}

/// Specialized card for product items
class ProductCard extends StatelessWidget {
  final String name;
  final String? sku;
  final String? barcode;
  final double price;
  final int? stock;
  final String? imageUrl;
  final String? category;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final bool isLowStock;
  final bool isOutOfStock;
  final bool showStock;

  const ProductCard({
    super.key,
    required this.name,
    this.sku,
    this.barcode,
    required this.price,
    this.stock,
    this.imageUrl,
    this.category,
    this.onTap,
    this.onLongPress,
    this.isLowStock = false,
    this.isOutOfStock = false,
    this.showStock = true,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return PabiliCard.elevated(
      onTap: onTap,
      onLongPress: onLongPress,
      padding: const EdgeInsets.all(DesignTokens.space3),
      child: Row(
        children: [
          _buildImage(context),
          const SizedBox(width: DesignTokens.space3),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: DesignTokens.weightSemiBold,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                if (sku != null || barcode != null) ...[
                  const SizedBox(height: DesignTokens.space1),
                  Text(
                    sku ?? barcode ?? '',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                      fontFamily: DesignTokens.fontFamilyMono,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
                if (category != null) ...[
                  const SizedBox(height: DesignTokens.space1),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: DesignTokens.space2,
                      vertical: DesignTokens.space1,
                    ),
                    decoration: BoxDecoration(
                      color: colorScheme.primaryContainer,
                      borderRadius: BorderRadius.circular(DesignTokens.radiusFull),
                    ),
                    child: Text(
                      category!,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: colorScheme.onPrimaryContainer,
                        fontWeight: DesignTokens.weightMedium,
                      ),
                    ),
                  ),
                ],
                if (showStock && stock != null) ...[
                  const SizedBox(height: DesignTokens.space2),
                  _buildStockIndicator(context),
                ],
              ],
            ),
          ),
          const SizedBox(width: DesignTokens.space3),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '₱${price.toStringAsFixed(2)}',
                style: theme.textTheme.headlineSmall?.copyWith(
                  fontWeight: DesignTokens.weightBold,
                  color: colorScheme.primary,
                  fontFamily: DesignTokens.fontFamilyMono,
                ),
              ),
              if (isOutOfStock)
                Container(
                  margin: const EdgeInsets.only(top: DesignTokens.space1),
                  padding: const EdgeInsets.symmetric(
                    horizontal: DesignTokens.space2,
                    vertical: DesignTokens.space1,
                  ),
                  decoration: BoxDecoration(
                    color: DesignTokens.errorLight,
                    borderRadius: BorderRadius.circular(DesignTokens.radiusFull),
                  ),
                  child: Text(
                    'OUT OF STOCK',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: DesignTokens.error,
                      fontWeight: DesignTokens.weightBold,
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildImage(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Container(
      width: 64,
      height: 64,
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(DesignTokens.radiusMd),
      ),
      child: imageUrl != null
          ? ClipRRect(
              borderRadius: BorderRadius.circular(DesignTokens.radiusMd),
              child: Image.network(
                imageUrl!,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => _buildPlaceholder(context),
              ),
            )
          : _buildPlaceholder(context),
    );
  }

  Widget _buildPlaceholder(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Icon(
        Icons.inventory_2_outlined,
        size: 32,
        color: theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.5),
      ),
    );
  }

  Widget _buildStockIndicator(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    if (stock == null) return const SizedBox.shrink();

    Color stockColor;
    String stockText;

    if (stock! <= 0) {
      stockColor = DesignTokens.error;
      stockText = 'Out of stock';
    } else if (stock! <= 5) {
      stockColor = DesignTokens.warning;
      stockText = 'Low stock: $stock left';
    } else {
      stockColor = DesignTokens.success;
      stockText = 'In stock: $stock';
    }

    return Row(
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(
            color: stockColor,
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: DesignTokens.space2),
        Text(
          stockText,
          style: theme.textTheme.bodySmall?.copyWith(
            color: stockColor,
            fontWeight: DesignTokens.weightMedium,
          ),
        ),
      ],
    );
  }
}

/// Card for cart items
class CartItemCard extends StatelessWidget {
  final String name;
  final String? variant;
  final int quantity;
  final double unitPrice;
  final double totalPrice;
  final String? imageUrl;
  final VoidCallback? onIncrement;
  final VoidCallback? onDecrement;
  final VoidCallback? onRemove;
  final VoidCallback? onTap;

  const CartItemCard({
    super.key,
    required this.name,
    this.variant,
    required this.quantity,
    required this.unitPrice,
    required this.totalPrice,
    this.imageUrl,
    this.onIncrement,
    this.onDecrement,
    this.onRemove,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return PabiliCard.filled(
      onTap: onTap,
      padding: const EdgeInsets.all(DesignTokens.space3),
      child: Row(
        children: [
          _buildImage(context),
          const SizedBox(width: DesignTokens.space3),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: DesignTokens.weightSemiBold,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                if (variant != null) ...[
                  const SizedBox(height: DesignTokens.space1),
                  Text(
                    variant!,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
                const SizedBox(height: DesignTokens.space2),
                Row(
                  children: [
                    Text(
                      '₱${unitPrice.toStringAsFixed(2)}',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontFamily: DesignTokens.fontFamilyMono,
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(width: DesignTokens.space3),
                    _buildQuantityControl(context),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: DesignTokens.space3),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '₱${totalPrice.toStringAsFixed(2)}',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: DesignTokens.weightBold,
                  fontFamily: DesignTokens.fontFamilyMono,
                ),
              ),
              IconButton(
                icon: Icon(
                  Icons.delete_outline,
                  size: 20,
                  color: colorScheme.error,
                ),
                onPressed: onRemove,
                tooltip: 'Remove',
                constraints: const BoxConstraints(
                  minWidth: 36,
                  minHeight: 36,
                ),
                padding: EdgeInsets.zero,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildImage(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Container(
      width: 56,
      height: 56,
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(DesignTokens.radiusMd),
      ),
      child: imageUrl != null
          ? ClipRRect(
              borderRadius: BorderRadius.circular(DesignTokens.radiusMd),
              child: Image.network(
                imageUrl!,
                fit: BoxFit.cover,
              ),
            )
          : Center(
              child: Icon(
                Icons.shopping_bag_outlined,
                size: 28,
                color: colorScheme.onSurfaceVariant.withValues(alpha: 0.5),
              ),
            ),
    );
  }

  Widget _buildQuantityControl(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Container(
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(DesignTokens.radiusMd),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            icon: Icon(Icons.remove, size: 18, color: colorScheme.onSurface),
            onPressed: onDecrement,
            constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
            padding: EdgeInsets.zero,
            tooltip: 'Decrease',
          ),
          Container(
            constraints: const BoxConstraints(minWidth: 40),
            alignment: Alignment.center,
            child: Text(
              '$quantity',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: DesignTokens.weightSemiBold,
                fontFamily: DesignTokens.fontFamilyMono,
              ),
            ),
          ),
          IconButton(
            icon: Icon(Icons.add, size: 18, color: colorScheme.onSurface),
            onPressed: onIncrement,
            constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
            padding: EdgeInsets.zero,
            tooltip: 'Increase',
          ),
        ],
      ),
    );
  }
}

/// Stat Card for dashboard
class StatCard extends StatelessWidget {
  final String title;
  final String value;
  final String? subtitle;
  final IconData icon;
  final Color? iconColor;
  final Color? backgroundColor;
  final VoidCallback? onTap;
  final Widget? trailing;

  const StatCard({
    super.key,
    required this.title,
    required this.value,
    this.subtitle,
    required this.icon,
    this.iconColor,
    this.backgroundColor,
    this.onTap,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return PabiliCard.elevated(
      onTap: onTap,
      padding: const EdgeInsets.all(DesignTokens.space4),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: (backgroundColor ?? iconColor ?? colorScheme.primary).withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(DesignTokens.radiusMd),
            ),
            child: Icon(
              icon,
              size: 24,
              color: iconColor ?? colorScheme.primary,
            ),
          ),
          const SizedBox(width: DesignTokens.space3),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                    fontWeight: DesignTokens.weightMedium,
                  ),
                ),
                const SizedBox(height: DesignTokens.space1),
                Text(
                  value,
                  style: theme.textTheme.headlineSmall?.copyWith(
                    fontWeight: DesignTokens.weightBold,
                    fontFamily: DesignTokens.fontFamilyMono,
                  ),
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: DesignTokens.space1),
                  Text(
                    subtitle!,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (trailing != null) trailing!,
        ],
      ),
    );
  }
}