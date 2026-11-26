import 'dart:async';

import 'package:flutter/material.dart';

import '../config/api_config.dart';
import '../config/app_theme.dart';
import '../models/order.dart';
import '../services/api_service.dart';
import '../utils/formatters.dart';
import '../widgets/common.dart';

/// Live order tracking: polls the API until the order is delivered/cancelled.
class OrderTrackingScreen extends StatefulWidget {
  final int orderId;
  final bool justPlaced;
  const OrderTrackingScreen({super.key, required this.orderId, this.justPlaced = false});

  @override
  State<OrderTrackingScreen> createState() => _OrderTrackingScreenState();
}

class _OrderTrackingScreenState extends State<OrderTrackingScreen> {
  final _api = ApiService.instance;
  Order? _order;
  String? _error;
  Timer? _poll;
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    _load();
    _poll = Timer.periodic(ApiConfig.orderPollInterval, (_) {
      if (_order?.isFinished ?? false) return;
      _load(silent: true);
    });
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && !(_order?.isFinished ?? true)) setState(() {});
    });
  }

  @override
  void dispose() {
    _poll?.cancel();
    _tick?.cancel();
    super.dispose();
  }

  Future<void> _load({bool silent = false}) async {
    try {
      final o = await _api.order(widget.orderId);
      if (!mounted) return;
      final changed = _order != null && _order!.status != o.status;
      setState(() {
        _order = o;
        _error = null;
      });
      if (changed) {
        showSnack(context, 'Order update: ${OrderStatusInfo.of(o.status, isDelivery: o.isDelivery).label}');
      }
    } catch (e) {
      if (mounted && !silent) setState(() => _error = e.toString());
    }
  }

  Future<void> _cancel() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Cancel order?'),
        content: const Text('You can only cancel before the restaurant confirms your order.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('No')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Yes, cancel', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      final o = await _api.cancelOrder(widget.orderId);
      if (!mounted) return;
      setState(() => _order = o);
      showSnack(context, 'Order cancelled');
    } catch (e) {
      if (mounted) showSnack(context, e.toString(), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final o = _order;
    return Scaffold(
      appBar: AppBar(title: Text(o == null ? 'Order' : o.orderNumber)),
      body: o == null
          ? (_error != null
              ? ErrorRetry(message: _error!, onRetry: _load)
              : const Center(child: CircularProgressIndicator()))
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  if (widget.justPlaced) _successBanner(),
                  _etaCard(o),
                  const SizedBox(height: 14),
                  SectionCard(title: 'Order Status', child: _timeline(o)),
                  const SizedBox(height: 14),
                  SectionCard(
                    title: 'Items (${o.itemCount})',
                    child: Column(
                      children: o.items
                          .map((i) => Padding(
                                padding: const EdgeInsets.symmetric(vertical: 5),
                                child: Row(children: [
                                  NetImage(i.imageUrl,
                                      width: 44, height: 44, radius: BorderRadius.circular(8)),
                                  const SizedBox(width: 10),
                                  Expanded(child: Text('${i.qty} × ${i.name}')),
                                  Text(money(i.lineTotal),
                                      style: const TextStyle(fontWeight: FontWeight.w600)),
                                ]),
                              ))
                          .toList(),
                    ),
                  ),
                  const SizedBox(height: 14),
                  SectionCard(
                    title: 'Payment',
                    child: Column(children: [
                      BillRow('Item total', o.subtotal),
                      if (o.discount > 0)
                        BillRow('Discount (${o.couponCode ?? ''})', -o.discount,
                            color: AppColors.success),
                      BillRow('Delivery fee', o.deliveryFee),
                      BillRow('GST', o.tax),
                      const Divider(height: 18),
                      BillRow('Total', o.total, bold: true),
                      const SizedBox(height: 6),
                      Row(children: [
                        Icon(o.paymentMethod == 'COD' ? Icons.payments_outlined : Icons.account_balance_wallet_outlined,
                            size: 18, color: Colors.grey.shade600),
                        const SizedBox(width: 6),
                        Text(o.paymentMethod == 'COD' ? 'Cash on Delivery' : 'Paid via ${o.wallet ?? 'wallet'}',
                            style: TextStyle(color: Colors.grey.shade600)),
                      ]),
                    ]),
                  ),
                  const SizedBox(height: 14),
                  SectionCard(
                    title: o.isDelivery ? 'Delivering to' : 'Pickup',
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(children: [
                        Icon(o.isDelivery ? Icons.location_on_outlined : Icons.storefront_outlined,
                            color: AppColors.primary),
                        const SizedBox(width: 8),
                        Expanded(child: Text(o.address)),
                      ]),
                      if (o.notes != null) ...[
                        const SizedBox(height: 8),
                        Text('Note: ${o.notes}', style: TextStyle(color: Colors.grey.shade600)),
                      ],
                    ]),
                  ),
                  if (o.status == 'pending') ...[
                    const SizedBox(height: 16),
                    OutlinedButton.icon(
                      onPressed: _cancel,
                      icon: const Icon(Icons.cancel_outlined, color: Colors.red),
                      label: const Text('Cancel Order', style: TextStyle(color: Colors.red)),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size.fromHeight(48),
                        side: const BorderSide(color: Colors.red),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                    ),
                  ],
                  const SizedBox(height: 24),
                ],
              ),
            ),
    );
  }

  Widget _successBanner() => Container(
        margin: const EdgeInsets.only(bottom: 14),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.success.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(14),
        ),
        child: const Row(children: [
          Icon(Icons.celebration, color: AppColors.success),
          SizedBox(width: 10),
          Expanded(
            child: Text('Order placed successfully! The restaurant will confirm shortly.',
                style: TextStyle(color: AppColors.success, fontWeight: FontWeight.w700)),
          ),
        ]),
      );

  Widget _etaCard(Order o) {
    final info = OrderStatusInfo.of(o.status, isDelivery: o.isDelivery);
    final placed = parseServerTime(o.createdAt);
    final due = placed.add(Duration(minutes: o.estimatedMins));
    final left = due.difference(DateTime.now());
    final String headline;
    if (o.status == 'cancelled') {
      headline = 'Order cancelled';
    } else if (o.status == 'delivered') {
      headline = o.isDelivery ? 'Delivered. Enjoy your meal! 😋' : 'Picked up. Enjoy! 😋';
    } else if (left.isNegative) {
      headline = 'Arriving any moment now';
    } else {
      final m = left.inMinutes;
      final s = (left.inSeconds % 60).toString().padLeft(2, '0');
      headline = '$m:$s min ${o.isDelivery ? 'to delivery' : 'to pickup'}';
    }
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: LinearGradient(colors: [info.color, info.color.withValues(alpha: 0.7)]),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(children: [
        Icon(info.icon, color: Colors.white, size: 44),
        const SizedBox(width: 14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(info.label,
                style: const TextStyle(color: Colors.white70, fontWeight: FontWeight.w600)),
            const SizedBox(height: 2),
            Text(headline,
                style: const TextStyle(
                    color: Colors.white, fontSize: 20, fontWeight: FontWeight.w900)),
            const SizedBox(height: 4),
            Text('Placed ${formatDateTime(placed)} • ETA ${formatTime(due)}',
                style: const TextStyle(color: Colors.white70, fontSize: 12)),
          ]),
        ),
      ]),
    );
  }

  Widget _timeline(Order o) {
    if (o.status == 'cancelled') {
      final ev = o.history.isNotEmpty ? o.history.last : null;
      return Row(children: [
        const Icon(Icons.cancel, color: Colors.red),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
              'Cancelled${ev?.note != null ? ' — ${ev!.note}' : ''}'
              '${ev != null ? ' at ${formatTime(parseServerTime(ev.createdAt))}' : ''}'),
        ),
      ]);
    }
    final steps = OrderStatusInfo.steps(o.isDelivery);
    final current = steps.indexOf(o.status);
    return Column(
      children: List.generate(steps.length, (i) {
        final info = OrderStatusInfo.of(steps[i], isDelivery: o.isDelivery);
        final done = i <= current;
        final isCurrent = i == current;
        final StatusEvent? event =
            o.history.where((h) => h.status == steps[i]).cast<StatusEvent?>().firstWhere(
                  (_) => true,
                  orElse: () => null,
                );
        final color = done ? info.color : Colors.grey.shade400;
        return IntrinsicHeight(
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            SizedBox(
              width: 34,
              child: Column(children: [
                Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    color: done ? color : Colors.transparent,
                    shape: BoxShape.circle,
                    border: Border.all(color: color, width: 2),
                  ),
                  child: Icon(done ? Icons.check : info.icon,
                      size: 15, color: done ? Colors.white : color),
                ),
                if (i < steps.length - 1)
                  Expanded(
                    child: Container(
                      width: 2,
                      color: i < current ? color : Colors.grey.shade300,
                    ),
                  ),
              ]),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(bottom: 18, top: 4),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(info.label,
                      style: TextStyle(
                        fontWeight: isCurrent ? FontWeight.w900 : FontWeight.w600,
                        color: done ? null : Colors.grey,
                      )),
                  if (event != null)
                    Text(
                        '${formatTime(parseServerTime(event.createdAt))}${event.note != null ? ' • ${event.note}' : ''}',
                        style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
                ]),
              ),
            ),
          ]),
        );
      }),
    );
  }
}
