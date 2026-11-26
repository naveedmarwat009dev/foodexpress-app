import 'package:flutter/material.dart';

/// Rs. 1,250
String money(num value) {
  final s = value.round().abs().toString();
  final buf = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) buf.write(',');
    buf.write(s[i]);
  }
  return '${value < 0 ? '-' : ''}Rs. $buf';
}

/// The API stores UTC timestamps as "YYYY-MM-DD HH:MM:SS".
DateTime parseServerTime(String raw) {
  final iso = raw.contains('T') ? raw : raw.replaceFirst(' ', 'T');
  final withZone = iso.endsWith('Z') ? iso : '${iso}Z';
  return (DateTime.tryParse(withZone) ?? DateTime.now().toUtc()).toLocal();
}

const _months = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
];

String formatTime(DateTime d) {
  final h = d.hour % 12 == 0 ? 12 : d.hour % 12;
  final m = d.minute.toString().padLeft(2, '0');
  return '$h:$m ${d.hour < 12 ? 'AM' : 'PM'}';
}

String formatDateTime(DateTime d) => '${d.day} ${_months[d.month - 1]}, ${formatTime(d)}';

String shortDay(String isoDate) {
  final d = DateTime.tryParse(isoDate);
  if (d == null) return isoDate;
  const days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
  return days[d.weekday - 1];
}

/// Order status presentation helpers.
class OrderStatusInfo {
  final String label;
  final IconData icon;
  final Color color;
  const OrderStatusInfo(this.label, this.icon, this.color);

  static OrderStatusInfo of(String status, {bool isDelivery = true}) {
    switch (status) {
      case 'pending':
        return const OrderStatusInfo('Order Placed', Icons.receipt_long, Colors.orange);
      case 'confirmed':
        return const OrderStatusInfo('Confirmed', Icons.thumb_up_alt_outlined, Colors.blue);
      case 'preparing':
        return const OrderStatusInfo('Preparing', Icons.soup_kitchen_outlined, Colors.deepPurple);
      case 'ready':
        return OrderStatusInfo(isDelivery ? 'Ready' : 'Ready for Pickup',
            Icons.inventory_2_outlined, Colors.teal);
      case 'out_for_delivery':
        return const OrderStatusInfo('On the Way', Icons.delivery_dining, Colors.indigo);
      case 'delivered':
        return OrderStatusInfo(isDelivery ? 'Delivered' : 'Picked Up',
            Icons.check_circle, Colors.green);
      case 'cancelled':
        return const OrderStatusInfo('Cancelled', Icons.cancel_outlined, Colors.red);
      default:
        return OrderStatusInfo(status, Icons.info_outline, Colors.grey);
    }
  }

  /// Ordered workflow steps for the tracking timeline.
  static List<String> steps(bool isDelivery) => isDelivery
      ? ['pending', 'confirmed', 'preparing', 'ready', 'out_for_delivery', 'delivered']
      : ['pending', 'confirmed', 'preparing', 'ready', 'delivered'];
}

void showSnack(BuildContext context, String msg, {bool error = false}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: Text(msg),
      backgroundColor: error ? Colors.red.shade700 : null,
      duration: const Duration(seconds: 2),
    ));
}
