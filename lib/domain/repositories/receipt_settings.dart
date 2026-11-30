class ReceiptSettings {
  final String header;
  final String footer;
  final int width;
  final bool autoPrint;
  final bool showTax;
  final bool showDiscount;
  final double taxRate;

  ReceiptSettings({
    required this.header,
    required this.footer,
    required this.width,
    required this.autoPrint,
    required this.showTax,
    required this.showDiscount,
    required this.taxRate,
  });

  factory ReceiptSettings.fromJson(Map<String, dynamic> json) {
    return ReceiptSettings(
      header: json['header'] as String? ?? '',
      footer: json['footer'] as String? ?? 'Thank you for your purchase!',
      width: json['width'] as int? ?? 58,
      autoPrint: json['autoPrint'] as bool? ?? false,
      showTax: json['showTax'] as bool? ?? true,
      showDiscount: json['showDiscount'] as bool? ?? true,
      taxRate: (json['taxRate'] as num?)?.toDouble() ?? 0.12,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'header': header,
      'footer': footer,
      'width': width,
      'autoPrint': autoPrint,
      'showTax': showTax,
      'showDiscount': showDiscount,
      'taxRate': taxRate,
    };
  }
}