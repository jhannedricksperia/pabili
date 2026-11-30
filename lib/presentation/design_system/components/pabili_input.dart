import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../tokens/design_tokens.dart';

/// PABILI Text Field - Consistent input styling
class PabiliTextField extends StatelessWidget {
  final TextEditingController? controller;
  final String? label;
  final String? hint;
  final String? helperText;
  final String? errorText;
  final IconData? prefixIcon;
  final Widget? prefix;
  final Widget? suffix;
  final Widget? suffixIcon;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final TextCapitalization textCapitalization;
  final bool obscureText;
  final bool readOnly;
  final bool enabled;
  final bool autofocus;
  final int? maxLines;
  final int? minLines;
  final int? maxLength;
  final List<TextInputFormatter>? inputFormatters;
  final ValueChanged<String>? onChanged;
  final VoidCallback? onTap;
  final VoidCallback? onEditingComplete;
  final ValueChanged<String>? onSubmitted;
  final FormFieldValidator<String>? validator;
  final FocusNode? focusNode;
  final AutovalidateMode autovalidateMode;
  final InputBorder? border;
  final EdgeInsetsGeometry? contentPadding;
  final TextStyle? style;
  final TextStyle? labelStyle;
  final TextStyle? hintStyle;
  final TextStyle? errorStyle;
  final TextStyle? helperStyle;
  final Color? fillColor;
  final bool filled;

  const PabiliTextField({
    super.key,
    this.controller,
    this.label,
    this.hint,
    this.helperText,
    this.errorText,
    this.prefixIcon,
    this.prefix,
    this.suffix,
    this.suffixIcon,
    this.keyboardType,
    this.textInputAction,
    this.textCapitalization = TextCapitalization.none,
    this.obscureText = false,
    this.readOnly = false,
    this.enabled = true,
    this.autofocus = false,
    this.maxLines = 1,
    this.minLines,
    this.maxLength,
    this.inputFormatters,
    this.onChanged,
    this.onTap,
    this.onEditingComplete,
    this.onSubmitted,
    this.validator,
    this.focusNode,
    this.autovalidateMode = AutovalidateMode.onUserInteraction,
    this.border,
    this.contentPadding,
    this.style,
    this.labelStyle,
    this.hintStyle,
    this.errorStyle,
    this.helperStyle,
    this.fillColor,
    this.filled = true,
  });

  // Specialized constructors
  const PabiliTextField.email({
    super.key,
    this.controller,
    this.label = 'Email',
    this.hint = 'Enter email address',
    this.helperText,
    this.errorText,
    this.prefixIcon = Icons.email_outlined,
    this.prefix,
    this.suffix,
    this.suffixIcon,
    this.textInputAction = TextInputAction.next,
    this.onChanged,
    this.onTap,
    this.onEditingComplete,
    this.onSubmitted,
    this.validator,
    this.focusNode,
    this.autovalidateMode = AutovalidateMode.onUserInteraction,
    this.enabled = true,
    this.readOnly = false,
    this.autofocus = false,
    this.inputFormatters,
    this.maxLength,
    this.filled = true,
    this.fillColor,
  })  : keyboardType = TextInputType.emailAddress,
        textCapitalization = TextCapitalization.none,
        obscureText = false,
        maxLines = 1,
        minLines = null,
        style = null,
        labelStyle = null,
        hintStyle = null,
        errorStyle = null,
        helperStyle = null,
        border = null,
        contentPadding = null;

  const PabiliTextField.password({
    super.key,
    this.controller,
    this.label = 'Password',
    this.hint = 'Enter password',
    this.helperText,
    this.errorText,
    this.prefixIcon = Icons.lock_outline,
    this.prefix,
    this.suffixIcon,
    this.textInputAction = TextInputAction.done,
    this.onChanged,
    this.onTap,
    this.onEditingComplete,
    this.onSubmitted,
    this.validator,
    this.focusNode,
    this.autovalidateMode = AutovalidateMode.onUserInteraction,
    this.enabled = true,
    this.readOnly = false,
    this.autofocus = false,
    this.maxLength,
    this.filled = true,
    this.fillColor,
  })  : keyboardType = TextInputType.visiblePassword,
        textCapitalization = TextCapitalization.none,
        obscureText = true,
        maxLines = 1,
        minLines = null,
        style = null,
        labelStyle = null,
        hintStyle = null,
        errorStyle = null,
        helperStyle = null,
        border = null,
        contentPadding = null,
        suffix = null,
        inputFormatters = null;

  const PabiliTextField.number({
    super.key,
    this.controller,
    this.label,
    this.hint,
    this.helperText,
    this.errorText,
    this.prefixIcon,
    this.prefix,
    this.suffix,
    this.suffixIcon,
    this.textInputAction = TextInputAction.next,
    this.onChanged,
    this.onTap,
    this.onEditingComplete,
    this.onSubmitted,
    this.validator,
    this.focusNode,
    this.autovalidateMode = AutovalidateMode.onUserInteraction,
    this.enabled = true,
    this.readOnly = false,
    this.autofocus = false,
    this.maxLength,
    this.filled = true,
    this.fillColor,
  })  : keyboardType = const TextInputType.numberWithOptions(decimal: true, signed: false),
        textCapitalization = TextCapitalization.none,
        obscureText = false,
        maxLines = 1,
        minLines = null,
        style = null,
        labelStyle = null,
        hintStyle = null,
        errorStyle = null,
        helperStyle = null,
        border = null,
        contentPadding = null,
        inputFormatters = [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))];

  const PabiliTextField.integer({
    super.key,
    this.controller,
    this.label,
    this.hint,
    this.helperText,
    this.errorText,
    this.prefixIcon,
    this.prefix,
    this.suffix,
    this.suffixIcon,
    this.textInputAction = TextInputAction.next,
    this.onChanged,
    this.onTap,
    this.onEditingComplete,
    this.onSubmitted,
    this.validator,
    this.focusNode,
    this.autovalidateMode = AutovalidateMode.onUserInteraction,
    this.enabled = true,
    this.readOnly = false,
    this.autofocus = false,
    this.maxLength,
    this.filled = true,
    this.fillColor,
  })  : keyboardType = TextInputType.number,
        textCapitalization = TextCapitalization.none,
        obscureText = false,
        maxLines = 1,
        minLines = null,
        style = null,
        labelStyle = null,
        hintStyle = null,
        errorStyle = null,
        helperStyle = null,
        border = null,
        contentPadding = null,
        inputFormatters = [FilteringTextInputFormatter.digitsOnly];

  const PabiliTextField.price({
    super.key,
    this.controller,
    this.label = 'Price',
    this.hint = '0.00',
    this.helperText,
    this.errorText,
    this.prefixIcon = Icons.attach_money,
    this.prefix,
    this.suffix,
    this.suffixIcon,
    this.textInputAction = TextInputAction.next,
    this.onChanged,
    this.onTap,
    this.onEditingComplete,
    this.onSubmitted,
    this.validator,
    this.focusNode,
    this.autovalidateMode = AutovalidateMode.onUserInteraction,
    this.enabled = true,
    this.readOnly = false,
    this.autofocus = false,
    this.maxLength = 10,
    this.filled = true,
    this.fillColor,
  })  : keyboardType = const TextInputType.numberWithOptions(decimal: true, signed: false),
        textCapitalization = TextCapitalization.none,
        obscureText = false,
        maxLines = 1,
        minLines = null,
        style = null,
        labelStyle = null,
        hintStyle = null,
        errorStyle = null,
        helperStyle = null,
        border = null,
        contentPadding = null,
        inputFormatters = [
          FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
          _DecimalTextInputFormatter(2),
        ];

  const PabiliTextField.barcode({
    super.key,
    this.controller,
    this.label = 'Barcode',
    this.hint = 'Scan or enter barcode',
    this.helperText,
    this.errorText,
    this.prefixIcon = Icons.qr_code_scanner,
    this.prefix,
    this.suffixIcon,
    this.textInputAction = TextInputAction.search,
    this.onChanged,
    this.onTap,
    this.onEditingComplete,
    this.onSubmitted,
    this.validator,
    this.focusNode,
    this.autovalidateMode = AutovalidateMode.onUserInteraction,
    this.enabled = true,
    this.readOnly = false,
    this.autofocus = true,
    this.maxLength = 20,
    this.filled = true,
    this.fillColor,
  })  : keyboardType = TextInputType.text,
        textCapitalization = TextCapitalization.characters,
        obscureText = false,
        maxLines = 1,
        minLines = null,
        style = null,
        labelStyle = null,
        hintStyle = null,
        errorStyle = null,
        helperStyle = null,
        border = null,
        contentPadding = null,
        suffix = null,
        inputFormatters = [FilteringTextInputFormatter.allow(RegExp(r'[A-Za-z0-9]')), UpperCaseTextFormatter()];

  const PabiliTextField.search({
    super.key,
    this.controller,
    this.label,
    this.hint = 'Search...',
    this.helperText,
    this.errorText,
    this.prefixIcon = Icons.search,
    this.prefix,
    this.suffixIcon,
    this.textInputAction = TextInputAction.search,
    this.onChanged,
    this.onTap,
    this.onEditingComplete,
    this.onSubmitted,
    this.validator,
    this.focusNode,
    this.autovalidateMode = AutovalidateMode.disabled,
    this.enabled = true,
    this.readOnly = false,
    this.autofocus = false,
    this.maxLength,
    this.filled = true,
    this.fillColor,
  })  : keyboardType = TextInputType.text,
        textCapitalization = TextCapitalization.none,
        obscureText = false,
        maxLines = 1,
        minLines = null,
        style = null,
        labelStyle = null,
        hintStyle = null,
        errorStyle = null,
        helperStyle = null,
        border = null,
        contentPadding = null,
        suffix = null,
        inputFormatters = null;

  const PabiliTextField.multiline({
    super.key,
    this.controller,
    this.label,
    this.hint,
    this.helperText,
    this.errorText,
    this.prefixIcon,
    this.prefix,
    this.suffix,
    this.suffixIcon,
    this.textInputAction = TextInputAction.newline,
    this.onChanged,
    this.onTap,
    this.onEditingComplete,
    this.onSubmitted,
    this.validator,
    this.focusNode,
    this.autovalidateMode = AutovalidateMode.onUserInteraction,
    this.enabled = true,
    this.readOnly = false,
    this.autofocus = false,
    this.maxLines = 4,
    this.minLines = 3,
    this.maxLength,
    this.filled = true,
    this.fillColor,
  })  : keyboardType = TextInputType.multiline,
        textCapitalization = TextCapitalization.sentences,
        obscureText = false,
        style = null,
        labelStyle = null,
        hintStyle = null,
        errorStyle = null,
        helperStyle = null,
        border = null,
        contentPadding = null,
        inputFormatters = null;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final hasError = errorText != null && errorText!.isNotEmpty;

    return TextFormField(
      controller: controller,
      focusNode: focusNode,
      keyboardType: keyboardType,
      textInputAction: textInputAction,
      textCapitalization: textCapitalization,
      obscureText: obscureText,
      readOnly: readOnly,
      enabled: enabled,
      autofocus: autofocus,
      maxLines: maxLines,
      minLines: minLines,
      maxLength: maxLength,
      inputFormatters: inputFormatters,
      onChanged: onChanged,
      onTap: onTap,
      onEditingComplete: onEditingComplete,
      onFieldSubmitted: onSubmitted,
      validator: validator,
      autovalidateMode: autovalidateMode,
      style: style ?? theme.textTheme.bodyLarge,
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        helperText: helperText,
        errorText: errorText,
        prefixIcon: prefixIcon != null ? Icon(prefixIcon) : null,
        prefix: prefix,
        suffix: suffix,
        suffixIcon: suffixIcon,
        filled: filled,
        fillColor: fillColor,
        contentPadding: contentPadding ??
            const EdgeInsets.symmetric(
              horizontal: DesignTokens.space4,
              vertical: DesignTokens.space3,
            ),
        border: border ??
            OutlineInputBorder(
              borderRadius: BorderRadius.circular(DesignTokens.radiusMd),
              borderSide: BorderSide(
                color: hasError ? colorScheme.error : colorScheme.outline,
                width: 1,
              ),
            ),
        enabledBorder: border ??
            OutlineInputBorder(
              borderRadius: BorderRadius.circular(DesignTokens.radiusMd),
              borderSide: BorderSide(
                color: hasError ? colorScheme.error : colorScheme.outline,
                width: 1,
              ),
            ),
        focusedBorder: border ??
            OutlineInputBorder(
              borderRadius: BorderRadius.circular(DesignTokens.radiusMd),
              borderSide: BorderSide(
                color: hasError ? colorScheme.error : colorScheme.primary,
                width: 2,
              ),
            ),
        errorBorder: border ??
            OutlineInputBorder(
              borderRadius: BorderRadius.circular(DesignTokens.radiusMd),
              borderSide: BorderSide(
                color: colorScheme.error,
                width: 1,
              ),
            ),
        focusedErrorBorder: border ??
            OutlineInputBorder(
              borderRadius: BorderRadius.circular(DesignTokens.radiusMd),
              borderSide: BorderSide(
                color: colorScheme.error,
                width: 2,
              ),
            ),
        disabledBorder: border ??
            OutlineInputBorder(
              borderRadius: BorderRadius.circular(DesignTokens.radiusMd),
              borderSide: BorderSide(
                color: colorScheme.outlineVariant,
                width: 1,
              ),
            ),
        labelStyle: labelStyle ?? theme.textTheme.bodyMedium?.copyWith(
          color: colorScheme.onSurfaceVariant,
        ),
        hintStyle: hintStyle ?? theme.textTheme.bodyMedium?.copyWith(
          color: colorScheme.onSurfaceVariant.withValues(alpha: 0.6),
        ),
        errorStyle: errorStyle ?? theme.textTheme.bodySmall?.copyWith(
          color: colorScheme.error,
        ),
        helperStyle: helperStyle ?? theme.textTheme.bodySmall?.copyWith(
          color: colorScheme.onSurfaceVariant,
        ),
        floatingLabelBehavior: FloatingLabelBehavior.auto,
        counterText: maxLength != null ? '' : null,
      ),
    );
  }
}

/// Custom formatter for decimal places
class _DecimalTextInputFormatter extends TextInputFormatter {
  final int decimalPlaces;

  _DecimalTextInputFormatter(this.decimalPlaces);

  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    final text = newValue.text;
    if (text.isEmpty) return newValue;

    // Allow only one decimal point
    if (text.split('.').length > 2) return oldValue;

    // Check decimal places
    if (text.contains('.')) {
      final decimals = text.split('.')[1];
      if (decimals.length > decimalPlaces) return oldValue;
    }

    // Prevent leading zeros (except for "0.")
    if (text.length > 1 && text.startsWith('0') && !text.startsWith('0.')) {
      return oldValue;
    }

    return newValue;
  }
}

/// Formatter for uppercase
class UpperCaseTextFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    return TextEditingValue(
      text: newValue.text.toUpperCase(),
      selection: newValue.selection,
    );
  }
}

/// PABILI Search Field with clear button
class PabiliSearchField extends StatefulWidget {
  final TextEditingController? controller;
  final String? hint;
  final ValueChanged<String>? onChanged;
  final VoidCallback? onClear;
  final VoidCallback? onSearch;
  final bool autofocus;
  final bool enabled;

  const PabiliSearchField({
    super.key,
    this.controller,
    this.hint = 'Search products...',
    this.onChanged,
    this.onClear,
    this.onSearch,
    this.autofocus = false,
    this.enabled = true,
  });

  @override
  State<PabiliSearchField> createState() => _PabiliSearchFieldState();
}

class _PabiliSearchFieldState extends State<PabiliSearchField> {
  late TextEditingController _controller;
  late FocusNode _focusNode;
  bool _hasText = false;

  @override
  void initState() {
    super.initState();
    _controller = widget.controller ?? TextEditingController();
    _focusNode = FocusNode();
    _hasText = _controller.text.isNotEmpty;
    _controller.addListener(_onTextChanged);
  }

  @override
  void dispose() {
    _controller.removeListener(_onTextChanged);
    if (widget.controller == null) {
      _controller.dispose();
    }
    _focusNode.dispose();
    super.dispose();
  }

  void _onTextChanged() {
    final hasText = _controller.text.isNotEmpty;
    if (hasText != _hasText) {
      setState(() => _hasText = hasText);
    }
    widget.onChanged?.call(_controller.text);
  }

  void _onClear() {
    _controller.clear();
    widget.onClear?.call();
    _focusNode.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return PabiliTextField.search(
      controller: _controller,
      focusNode: _focusNode,
      hint: widget.hint,
      autofocus: widget.autofocus,
      enabled: widget.enabled,
      onChanged: widget.onChanged,
      onSubmitted: (_) => widget.onSearch?.call(),
      suffixIcon: _hasText
          ? IconButton(
              icon: Icon(Icons.clear, color: theme.colorScheme.onSurfaceVariant),
              onPressed: _onClear,
              tooltip: 'Clear',
              constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
              padding: EdgeInsets.zero,
            )
          : null,
    );
  }
}

/// PABILI Quantity Input with +/- buttons
class PabiliQuantityInput extends StatelessWidget {
  final int value;
  final int min;
  final int? max;
  final ValueChanged<int>? onChanged;
  final String? label;
  final bool enabled;
  final EdgeInsetsGeometry? padding;

  const PabiliQuantityInput({
    super.key,
    required this.value,
    this.min = 0,
    this.max,
    this.onChanged,
    this.label,
    this.enabled = true,
    this.padding,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final canDecrement = value > min && enabled;
    final canIncrement = max == null || value < max!;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (label != null) ...[
          Text(
            label!,
            style: theme.textTheme.labelMedium?.copyWith(
              color: colorScheme.onSurfaceVariant,
              fontWeight: DesignTokens.weightMedium,
            ),
          ),
          const SizedBox(height: DesignTokens.space2),
        ],
        Container(
          decoration: BoxDecoration(
            color: enabled ? colorScheme.surface : colorScheme.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(DesignTokens.radiusMd),
            border: Border.all(
              color: enabled ? colorScheme.outline : colorScheme.outlineVariant,
              width: 1,
            ),
          ),
          padding: padding ?? const EdgeInsets.symmetric(horizontal: DesignTokens.space2),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                icon: Icon(Icons.remove, size: 20, color: colorScheme.onSurface),
                onPressed: canDecrement ? () => onChanged?.call(value - 1) : null,
                constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
                padding: EdgeInsets.zero,
                tooltip: 'Decrease',
              ),
              Container(
                width: 60,
                alignment: Alignment.center,
                child: Text(
                  '$value',
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: DesignTokens.weightBold,
                    fontFamily: DesignTokens.fontFamilyMono,
                    color: enabled ? colorScheme.onSurface : colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
              IconButton(
                icon: Icon(Icons.add, size: 20, color: colorScheme.onSurface),
                onPressed: canIncrement ? () => onChanged?.call(value + 1) : null,
                constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
                padding: EdgeInsets.zero,
                tooltip: 'Increase',
              ),
            ],
          ),
        ),
      ],
    );
  }
}