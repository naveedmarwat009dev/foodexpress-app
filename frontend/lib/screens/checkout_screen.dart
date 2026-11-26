import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../config/app_theme.dart';
import '../models/app_config.dart';
import '../providers/auth_provider.dart';
import '../providers/cart_provider.dart';
import '../services/api_service.dart';
import '../utils/formatters.dart';
import '../widgets/common.dart';
import 'order_tracking_screen.dart';

class CheckoutScreen extends StatefulWidget {
  const CheckoutScreen({super.key});
  @override
  State<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends State<CheckoutScreen> {
  final _api = ApiService.instance;
  final _address = TextEditingController();
  final _phone = TextEditingController();
  final _notes = TextEditingController();
  final _couponCtrl = TextEditingController();

  AppConfig _config = AppConfig.fallback();
  List<Coupon> _coupons = [];
  bool _isDelivery = true;
  String _payment = 'COD';
  String? _wallet;
  String? _appliedCoupon;
  double _discount = 0;
  bool _applying = false;
  bool _placing = false;

  @override
  void initState() {
    super.initState();
    _phone.text = context.read<AuthProvider>().user?.phone ?? '';
    _load();
  }

  Future<void> _load() async {
    try {
      final results = await Future.wait([_api.config(), _api.coupons()]);
      if (!mounted) return;
      setState(() {
        _config = results[0] as AppConfig;
        _coupons = results[1] as List<Coupon>;
        _wallet = _config.wallets.isNotEmpty ? _config.wallets.first.name : null;
      });
    } catch (_) {}
  }

  @override
  void dispose() {
    for (final c in [_address, _phone, _notes, _couponCtrl]) {
      c.dispose();
    }
    super.dispose();
  }

  late CartProvider _cart = context.read<CartProvider>();

  double get _subtotal => _cart.subtotal;
  double get _deliveryFee =>
      _isDelivery && _subtotal < _config.freeDeliveryAbove ? _config.deliveryFee : 0;
  double get _tax => ((_subtotal - _discount).clamp(0.0, double.infinity)) * _config.taxRate;
  double get _total => (_subtotal - _discount).clamp(0.0, double.infinity) + _tax + _deliveryFee;
  int get _eta {
    final overhead = ((_cart.count - 1).clamp(0, 999) ~/ 3) * 2;
    return _cart.maxPrepTime + overhead + (_isDelivery ? 20 : 5);
  }

  Future<void> _applyCoupon([String? code]) async {
    final c = (code ?? _couponCtrl.text).trim().toUpperCase();
    if (c.isEmpty) return;
    _couponCtrl.text = c;
    FocusScope.of(context).unfocus();
    setState(() => _applying = true);
    try {
      final d = await _api.validateCoupon(c, _subtotal);
      if (!mounted) return;
      setState(() {
        _appliedCoupon = c;
        _discount = d;
      });
      showSnack(context, '🎉 $c applied — you save ${money(d)}');
    } catch (e) {
      if (mounted) showSnack(context, e.toString(), error: true);
    } finally {
      if (mounted) setState(() => _applying = false);
    }
  }

  void _removeCoupon() => setState(() {
        _appliedCoupon = null;
        _discount = 0;
        _couponCtrl.clear();
      });

  Future<void> _placeOrder() async {
    if (_isDelivery && _address.text.trim().length < 5) {
      showSnack(context, 'Please enter your full delivery address', error: true);
      return;
    }
    if (_payment == 'Digital') {
      final confirmed = await _confirmDigitalPayment();
      if (confirmed != true) return;
    }
    if (!mounted) return;
    final cart = _cart;
    setState(() => _placing = true);
    try {
      final order = await _api.placeOrder({
        'items': cart.items.map((c) => {'food_id': c.food.id, 'qty': c.qty}).toList(),
        'is_delivery': _isDelivery,
        'address': _address.text.trim(),
        'phone': _phone.text.trim(),
        'notes': _notes.text.trim(),
        'payment_method': _payment,
        'wallet': _payment == 'Digital' ? _wallet : null,
        'coupon_code': _appliedCoupon,
      });
      cart.clear();
      if (!mounted) return;
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => OrderTrackingScreen(orderId: order.id, justPlaced: true)),
        (r) => r.isFirst,
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _placing = false);
      showSnack(context, e.toString(), error: true);
    }
  }

  Future<bool?> _confirmDigitalPayment() {
    final wallet = _config.wallets.firstWhere((w) => w.name == _wallet,
        orElse: () => _config.wallets.first);
    return showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        title: const Text('Confirm Payment'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Transfer ${money(_total)} to:'),
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.06),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppColors.primary.withValues(alpha: 0.3)),
              ),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(wallet.name,
                    style: const TextStyle(
                        color: AppColors.primary, fontWeight: FontWeight.w800, fontSize: 16)),
                const SizedBox(height: 4),
                SelectableText(wallet.account,
                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
              ]),
            ),
            const SizedBox(height: 12),
            Text('Tap "Payment Done" after your transfer is complete.',
                style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true), child: const Text('Payment Done')),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cart = _cart = context.watch<CartProvider>();

    return Scaffold(
      appBar: AppBar(title: const Text('Checkout')),
      body: _placing
          ? const Center(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                CircularProgressIndicator(),
                SizedBox(height: 16),
                Text('Placing your order…'),
              ]),
            )
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                // ---------- Items ----------
                SectionCard(
                  title: 'Order Summary',
                  child: Column(
                    children: cart.items
                        .map((c) => Padding(
                              padding: const EdgeInsets.symmetric(vertical: 4),
                              child: Row(children: [
                                Text('${c.qty}×',
                                    style: const TextStyle(
                                        color: AppColors.primary, fontWeight: FontWeight.w800)),
                                const SizedBox(width: 8),
                                Expanded(child: Text(c.food.name)),
                                Text(money(c.lineTotal),
                                    style: const TextStyle(fontWeight: FontWeight.w600)),
                              ]),
                            ))
                        .toList(),
                  ),
                ),
                const SizedBox(height: 14),
                // ---------- Delivery / pickup ----------
                Row(children: [
                  Expanded(
                      child: _optionCard(Icons.delivery_dining, 'Delivery',
                          '~${_isDelivery ? _eta : _eta + 15} min', _isDelivery,
                          () => setState(() => _isDelivery = true))),
                  const SizedBox(width: 12),
                  Expanded(
                      child: _optionCard(Icons.storefront_outlined, 'Pickup',
                          '~${_isDelivery ? _eta - 15 : _eta} min', !_isDelivery,
                          () => setState(() => _isDelivery = false))),
                ]),
                const SizedBox(height: 14),
                SectionCard(
                  title: _isDelivery ? 'Delivery Details' : 'Contact Details',
                  child: Column(children: [
                    if (_isDelivery) ...[
                      TextField(
                        controller: _address,
                        maxLines: 2,
                        minLines: 1,
                        decoration: const InputDecoration(
                          labelText: 'Delivery address',
                          hintText: 'House #, street, area, Lahore',
                          prefixIcon: Icon(Icons.location_on_outlined),
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],
                    TextField(
                      controller: _phone,
                      keyboardType: TextInputType.phone,
                      decoration: const InputDecoration(
                          labelText: 'Phone number', prefixIcon: Icon(Icons.phone_outlined)),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _notes,
                      decoration: const InputDecoration(
                        labelText: 'Instructions (optional)',
                        hintText: 'e.g. less spicy, ring the bell',
                        prefixIcon: Icon(Icons.sticky_note_2_outlined),
                      ),
                    ),
                  ]),
                ),
                const SizedBox(height: 14),
                // ---------- Coupon ----------
                SectionCard(
                  title: 'Promo Code',
                  child: _appliedCoupon != null
                      ? Row(children: [
                          const Icon(Icons.check_circle, color: AppColors.success),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text('$_appliedCoupon applied (−${money(_discount)})',
                                style: const TextStyle(
                                    color: AppColors.success, fontWeight: FontWeight.w700)),
                          ),
                          TextButton(onPressed: _removeCoupon, child: const Text('Remove')),
                        ])
                      : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Row(children: [
                            Expanded(
                              child: TextField(
                                controller: _couponCtrl,
                                textCapitalization: TextCapitalization.characters,
                                decoration: const InputDecoration(
                                    hintText: 'Enter code',
                                    prefixIcon: Icon(Icons.local_offer_outlined)),
                                onSubmitted: (_) => _applyCoupon(),
                              ),
                            ),
                            const SizedBox(width: 8),
                            ElevatedButton(
                              onPressed: _applying ? null : () => _applyCoupon(),
                              child: Text(_applying ? '…' : 'Apply'),
                            ),
                          ]),
                          if (_coupons.isNotEmpty) ...[
                            const SizedBox(height: 10),
                            Wrap(
                              spacing: 8,
                              runSpacing: 6,
                              children: _coupons
                                  .map((c) => ActionChip(
                                        label: Text(c.code),
                                        tooltip: c.description,
                                        onPressed: () => _applyCoupon(c.code),
                                      ))
                                  .toList(),
                            ),
                          ],
                        ]),
                ),
                const SizedBox(height: 14),
                // ---------- Payment ----------
                SectionCard(
                  title: 'Payment Method',
                  child: Column(children: [
                    _paymentTile('COD', Icons.payments_outlined, 'Cash on Delivery',
                        'Pay when you receive your order'),
                    const SizedBox(height: 8),
                    _paymentTile('Digital', Icons.account_balance_wallet_outlined,
                        'Digital Wallet / Bank', 'EasyPaisa, JazzCash, NayaPay, bank transfer'),
                    if (_payment == 'Digital' && _config.wallets.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: _config.wallets
                            .map((w) => ChoiceChip(
                                  label: Text(w.name),
                                  selected: _wallet == w.name,
                                  onSelected: (_) => setState(() => _wallet = w.name),
                                ))
                            .toList(),
                      ),
                    ],
                  ]),
                ),
                const SizedBox(height: 14),
                // ---------- Bill ----------
                SectionCard(
                  title: 'Bill Details',
                  child: Column(children: [
                    BillRow('Item total', _subtotal),
                    if (_discount > 0)
                      BillRow('Discount ($_appliedCoupon)', -_discount, color: AppColors.success),
                    BillRow('Delivery fee', _deliveryFee),
                    BillRow('GST (${(_config.taxRate * 100).toStringAsFixed(0)}%)', _tax),
                    const Divider(height: 20),
                    BillRow('To Pay', _total, bold: true),
                    if (_isDelivery && _deliveryFee > 0)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(
                          'Add ${money(_config.freeDeliveryAbove - _subtotal)} more for FREE delivery',
                          style: const TextStyle(color: AppColors.primary, fontSize: 12),
                        ),
                      ),
                  ]),
                ),
                const SizedBox(height: 90),
              ],
            ),
      bottomNavigationBar: _placing
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                child: SizedBox(
                  height: 54,
                  child: ElevatedButton(
                    onPressed: cart.isEmpty ? null : _placeOrder,
                    child: Text(_payment == 'COD'
                        ? 'Place Order  •  ${money(_total)}'
                        : 'Proceed to Pay  •  ${money(_total)}'),
                  ),
                ),
              ),
            ),
    );
  }

  Widget _optionCard(
      IconData icon, String label, String sub, bool selected, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(vertical: 16),
        decoration: BoxDecoration(
          color: selected
              ? AppColors.primary.withValues(alpha: 0.08)
              : Theme.of(context).cardTheme.color,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
              color: selected ? AppColors.primary : Colors.grey.withValues(alpha: 0.3),
              width: selected ? 2 : 1),
        ),
        child: Column(children: [
          Icon(icon, size: 30, color: selected ? AppColors.primary : Colors.grey),
          const SizedBox(height: 6),
          Text(label,
              style: TextStyle(
                  fontWeight: FontWeight.w800, color: selected ? AppColors.primary : null)),
          Text(sub, style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
        ]),
      ),
    );
  }

  Widget _paymentTile(String value, IconData icon, String title, String sub) {
    final selected = _payment == value;
    return InkWell(
      onTap: () => setState(() => _payment = value),
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
              color: selected ? AppColors.primary : Colors.grey.withValues(alpha: 0.3),
              width: selected ? 2 : 1),
        ),
        child: Row(children: [
          Icon(icon, color: selected ? AppColors.primary : Colors.grey),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
              Text(sub, style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
            ]),
          ),
          Icon(selected ? Icons.check_circle : Icons.circle_outlined,
              color: selected ? AppColors.primary : Colors.grey),
        ]),
      ),
    );
  }
}
