import 'dart:async';

import 'package:flutter/material.dart';

import '../../config/app_theme.dart';
import '../../models/order.dart';
import '../../services/api_service.dart';
import '../../utils/formatters.dart';
import '../../widgets/common.dart';
import '../order_tracking_screen.dart';

const _filters = {
  'active': 'Active',
  'pending': 'New',
  'preparing': 'Preparing',
  'out_for_delivery': 'On the way',
  'delivered': 'Delivered',
  'cancelled': 'Cancelled',
  'all': 'All',
};

/// Kitchen / dispatch board for admins. Auto-refreshes every 10 seconds.
class AdminOrdersScreen extends StatefulWidget {
  const AdminOrdersScreen({super.key});
  @override
  State<AdminOrdersScreen> createState() => _AdminOrdersScreenState();
}

class _AdminOrdersScreenState extends State<AdminOrdersScreen> {
  final _api = ApiService.instance;
  String _filter = 'active';
  List<Order>? _orders;
  String? _error;
  final Set<int> _busy = {};
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _load();
    _timer = Timer.periodic(const Duration(seconds: 10), (_) => _load());
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final list = await _api.adminOrders(status: _filter);
      if (!mounted) return;
      setState(() {
        _orders = list;
        _error = null;
      });
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    }
  }

  /// Next actions an admin can take for an order in its current status.
  List<(String, String, Color)> _actions(Order o) {
    switch (o.status) {
      case 'pending':
        return [('confirmed', 'Accept', Colors.green), ('cancelled', 'Reject', Colors.red)];
      case 'confirmed':
        return [('preparing', 'Start cooking', Colors.deepPurple), ('cancelled', 'Cancel', Colors.red)];
      case 'preparing':
        return [('ready', 'Mark ready', Colors.teal)];
      case 'ready':
        return o.isDelivery
            ? [('out_for_delivery', 'Send rider', Colors.indigo)]
            : [('delivered', 'Picked up', Colors.green)];
      case 'out_for_delivery':
        return [('delivered', 'Delivered', Colors.green)];
      default:
        return [];
    }
  }

  Future<void> _advance(Order o, String status) async {
    setState(() => _busy.add(o.id));
    try {
      await _api.adminSetStatus(o.id, status);
      if (mounted) {
        showSnack(context,
            '${o.orderNumber} → ${OrderStatusInfo.of(status, isDelivery: o.isDelivery).label}');
      }
      await _load();
    } catch (e) {
      if (mounted) showSnack(context, e.toString(), error: true);
    } finally {
      if (mounted) setState(() => _busy.remove(o.id));
    }
  }

  @override
  Widget build(BuildContext context) {
    final orders = _orders;
    return Scaffold(
      appBar: AppBar(title: const Text('Manage Orders')),
      body: Column(children: [
        SizedBox(
          height: 52,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
            children: _filters.entries
                .map((e) => Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(e.value),
                        selected: _filter == e.key,
                        onSelected: (_) {
                          setState(() {
                            _filter = e.key;
                            _orders = null;
                          });
                          _load();
                        },
                      ),
                    ))
                .toList(),
          ),
        ),
        Expanded(
          child: orders == null
              ? (_error != null
                  ? ErrorRetry(message: _error!, onRetry: _load)
                  : const Center(child: CircularProgressIndicator()))
              : orders.isEmpty
                  ? const EmptyState(
                      icon: Icons.inbox_outlined,
                      title: 'No orders here',
                      subtitle: 'New orders appear automatically')
                  : RefreshIndicator(
                      onRefresh: _load,
                      child: ListView.builder(
                        padding: const EdgeInsets.all(12),
                        itemCount: orders.length,
                        itemBuilder: (_, i) => _card(orders[i]),
                      ),
                    ),
        ),
      ]),
    );
  }

  Widget _card(Order o) {
    final busy = _busy.contains(o.id);
    final age = DateTime.now().difference(parseServerTime(o.createdAt));
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Card(
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => Navigator.push(
              context, MaterialPageRoute(builder: (_) => OrderTrackingScreen(orderId: o.id))),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(
                  child: Text(o.orderNumber,
                      style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                ),
                StatusBadge(o.status, isDelivery: o.isDelivery),
              ]),
              const SizedBox(height: 6),
              Row(children: [
                Icon(Icons.person_outline, size: 16, color: Colors.grey.shade600),
                const SizedBox(width: 4),
                Text(o.customerName),
                const SizedBox(width: 12),
                Icon(o.isDelivery ? Icons.delivery_dining : Icons.storefront,
                    size: 16, color: Colors.grey.shade600),
                const SizedBox(width: 4),
                Text(o.isDelivery ? 'Delivery' : 'Pickup'),
                const Spacer(),
                Text(age.inMinutes < 60 ? '${age.inMinutes} min ago' : formatDateTime(parseServerTime(o.createdAt)),
                    style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
              ]),
              if (o.isDelivery) ...[
                const SizedBox(height: 4),
                Text(o.address,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
              ],
              const SizedBox(height: 8),
              Row(children: [
                Text('${money(o.total)} • ${o.itemCount} items • ${o.paymentMethod}',
                    style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.primary)),
              ]),
              if (_actions(o).isNotEmpty) ...[
                const SizedBox(height: 10),
                busy
                    ? const LinearProgressIndicator()
                    : Row(
                        children: _actions(o)
                            .map((a) => Expanded(
                                  child: Padding(
                                    padding: const EdgeInsets.only(right: 8),
                                    child: ElevatedButton(
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: a.$3,
                                        padding: const EdgeInsets.symmetric(vertical: 10),
                                      ),
                                      onPressed: () => _advance(o, a.$1),
                                      child: Text(a.$2),
                                    ),
                                  ),
                                ))
                            .toList(),
                      ),
              ],
            ]),
          ),
        ),
      ),
    );
  }
}
