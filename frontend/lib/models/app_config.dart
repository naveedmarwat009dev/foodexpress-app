double _d(dynamic v) => (v as num?)?.toDouble() ?? 0.0;

class Wallet {
  final String name;
  final String account;
  Wallet(this.name, this.account);
}

/// Business settings served by `GET /api/config`.
class AppConfig {
  final double deliveryFee;
  final double freeDeliveryAbove;
  final double taxRate;
  final List<Wallet> wallets;

  AppConfig({
    required this.deliveryFee,
    required this.freeDeliveryAbove,
    required this.taxRate,
    required this.wallets,
  });

  factory AppConfig.fallback() => AppConfig(
        deliveryFee: 100,
        freeDeliveryAbove: 2500,
        taxRate: 0.05,
        wallets: [Wallet('EasyPaisa', '0300-1234567')],
      );

  factory AppConfig.fromJson(Map<String, dynamic> j) => AppConfig(
        deliveryFee: _d(j['delivery_fee']),
        freeDeliveryAbove: _d(j['free_delivery_above']),
        taxRate: _d(j['tax_rate']),
        wallets: ((j['wallets'] as List?) ?? [])
            .map((w) => Wallet(w['name'] ?? '', w['account'] ?? ''))
            .toList(),
      );
}

class Coupon {
  final String code;
  final String description;
  final double minOrder;

  Coupon({required this.code, required this.description, required this.minOrder});

  factory Coupon.fromJson(Map<String, dynamic> j) => Coupon(
        code: j['code'] ?? '',
        description: j['description'] ?? '',
        minOrder: _d(j['min_order']),
      );
}
