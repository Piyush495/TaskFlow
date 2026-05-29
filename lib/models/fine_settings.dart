class FineSettings {
  final double ratePerMinute;
  final String currencyCode;
  final String currencySymbol;

  const FineSettings({
    this.ratePerMinute = 0,
    this.currencyCode = 'USD',
    this.currencySymbol = 'USD',
  });

  FineSettings copyWith({
    double? ratePerMinute,
    String? currencyCode,
    String? currencySymbol,
  }) {
    return FineSettings(
      ratePerMinute: ratePerMinute ?? this.ratePerMinute,
      currencyCode: currencyCode ?? this.currencyCode,
      currencySymbol: currencySymbol ?? this.currencySymbol,
    );
  }

  Map<String, dynamic> toJson() => {
    'ratePerMinute': ratePerMinute,
    'currencyCode': currencyCode,
    'currencySymbol': currencySymbol,
  };

  factory FineSettings.fromJson(Map<String, dynamic> json) => FineSettings(
    ratePerMinute: ((json['ratePerMinute'] as num?) ?? 0).toDouble(),
    currencyCode: (json['currencyCode'] as String?) ?? 'USD',
    currencySymbol: (json['currencySymbol'] as String?) ?? 'USD',
  );
}
