import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../config/app_theme.dart';
import '../models/order.dart';
import '../providers/cart_provider.dart';
import '../services/api_service.dart';
import '../utils/formatters.dart';
import '../widgets/common.dart';
import 'cart_screen.dart';
import 'order_tracking_screen.dart';

class OrdersScreen extends StatefulWidget {
  const OrdersScreen({super.key});
  @override
  State<OrdersScreen> createState() => _OrdersScreenState();
}

class _OrdersScreenState extends State<OrdersScreen> {
  final _api = ApiService.instance;
  List<Order>? _orders;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final list = await _api.myOrders();
      if (!mounted) return;
      setState(() {
        _orders = list;
        _error = null;
      });
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    }
  }

  Future<void> _reorder(Order summary) async {
    final cart = context.read<CartProvider>();
    try {
      final detail = await _api.order(summary.id);
      var added = 0;
      for (final item in detail.items) {
        try {
          final food = await _api.food(item.foodId);
          if (food.isAvailable) {
            cart.add(food, qty: item.qty);
            added++;
          }
        } catch (_) {/* item removed from menu */}
      }
      if (!mounted) return;
      if (added == 0) {
        showSnack(context, 'These items are no longer available', error: true);
        return;
      }
      Navigator.push(context, MaterialPageRoute(builder: (_) => const CartScreen()));
    } catch (e) {
      if (mounted) showSnack(context, e.toString(), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final orders = _orders;
    Widget body;
    if (orders == null) {
      body = _error != null
          ? ErrorRetry(message: _error!, onRetry: _load)
          : const Center(child: CircularProgressIndicator());
    } else if (orders.isEmpty) {
      body = const EmptyState(
        icon: Icons.receipt_long_outlined,
        title: 'No orders yet',
        subtitle: 'Your order history will appear here',
      );
    } else {
      final active = orders.where((o) => !o.isFinished).toList();
      final past = orders.where((o) => o.isFinished).toList();
      body = RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (active.isNotEmpty) ...[
              const _Header('Active orders'),
              ...active.map(_card),
              const SizedBox(height: 8),
            ],
            if (past.isNotEmpty) ...[
              const _Header('Past orders'),
              ...past.map(_card),
            ],
          ],
        ),
      );
    }
    return Scaffold(appBar: AppBar(title: const Text('My Orders')), body: body);
  }

  Widget _card(Order o) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Card(
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () async {
              await Navigator.push(context,
                  MaterialPageRoute(builder: (_) => OrderTrackingScreen(orderId: o.id)));
              _load();
            },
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
                Text(
                  '${formatDateTime(parseServerTime(o.createdAt))} • ${o.itemCount} items • ${o.isDelivery ? 'Delivery' : 'Pickup'}',
                  style: TextStyle(color: Colors.grey.shade600, fontSize: 12),
                ),
                const SizedBox(height: 10),
                Row(children: [
                  Text(money(o.total),
                      style: const TextStyle(
                          color: AppColors.primary, fontWeight: FontWeight.w900, fontSize: 16)),
                  const Spacer(),
                  if (o.isFinished)
                    TextButton.icon(
                      onPressed: () => _reorder(o),
                      icon: const Icon(Icons.replay, size: 18),
                      label: const Text('Reorder'),
                    )
                  else
                    const Row(children: [
                      Text('Track', style: TextStyle(fontWeight: FontWeight.w700)),
                      Icon(Icons.chevron_right),
                    ]),
                ]),
              ]),
            ),
          ),
        ),
      );
}

class _Header extends StatelessWidget {
  final String text;
  const _Header(this.text);
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 8, left: 4),
        child: Text(text, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
      );
}
