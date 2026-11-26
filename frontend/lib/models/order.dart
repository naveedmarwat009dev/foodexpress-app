double _d(dynamic v) => (v as num?)?.toDouble() ?? 0.0;
int _i(dynamic v) => (v as num?)?.toInt() ?? 0;

class OrderItem {
  final int foodId;
  final String name;
  final String imageUrl;
  final double unitPrice;
  final int qty;

  OrderItem({
    required this.foodId,
    required this.name,
    required this.imageUrl,
    required this.unitPrice,
    required this.qty,
  });

  double get lineTotal => unitPrice * qty;

  factory OrderItem.fromJson(Map<String, dynamic> j) => OrderItem(
        foodId: _i(j['food_id']),
        name: j['name'] ?? '',
        imageUrl: j['image_url'] ?? '',
        unitPrice: _d(j['unit_price']),
        qty: _i(j['qty']),
      );
}

class StatusEvent {
  final String status;
  final String? note;
  final String createdAt;

  StatusEvent({required this.status, this.note, required this.createdAt});

  factory StatusEvent.fromJson(Map<String, dynamic> j) => StatusEvent(
        status: j['status'] ?? '',
        note: j['note'],
        createdAt: j['created_at'] ?? '',
      );
}

/// Works for both the order list (no items) and the detail endpoint.
class Order {
  final int id;
  final String orderNumber;
  final String customerName;
  final bool isDelivery;
  final String address;
  final String? phone;
  final String? notes;
  final String paymentMethod;
  final String? wallet;
  final double subtotal;
  final double deliveryFee;
  final double discount;
  final double tax;
  final double total;
  final String? couponCode;
  final String status;
  final int estimatedMins;
  final String createdAt;
  final int itemCount;
  final List<OrderItem> items;
  final List<StatusEvent> history;

  Order({
    required this.id,
    required this.orderNumber,
    required this.customerName,
    required this.isDelivery,
    required this.address,
    this.phone,
    this.notes,
    required this.paymentMethod,
    this.wallet,
    required this.subtotal,
    required this.deliveryFee,
    required this.discount,
    required this.tax,
    required this.total,
    this.couponCode,
    required this.status,
    required this.estimatedMins,
    required this.createdAt,
    required this.itemCount,
    this.items = const [],
    this.history = const [],
  });

  bool get isFinished => status == 'delivered' || status == 'cancelled';

  factory Order.fromJson(Map<String, dynamic> j) => Order(
        id: _i(j['id']),
        orderNumber: j['order_number'] ?? '',
        customerName: j['customer_name'] ?? '',
        isDelivery: j['is_delivery'] == true,
        address: j['address'] ?? '',
        phone: j['phone'],
        notes: j['notes'],
        paymentMethod: j['payment_method'] ?? 'COD',
        wallet: j['wallet'],
        subtotal: _d(j['subtotal']),
        deliveryFee: _d(j['delivery_fee']),
        discount: _d(j['discount']),
        tax: _d(j['tax']),
        total: _d(j['total']),
        couponCode: j['coupon_code'],
        status: j['status'] ?? 'pending',
        estimatedMins: _i(j['estimated_mins']),
        createdAt: j['created_at'] ?? '',
        itemCount: _i(j['item_count']),
        items: ((j['items'] as List?) ?? [])
            .map((e) => OrderItem.fromJson(e as Map<String, dynamic>))
            .toList(),
        history: ((j['history'] as List?) ?? [])
            .map((e) => StatusEvent.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
}
