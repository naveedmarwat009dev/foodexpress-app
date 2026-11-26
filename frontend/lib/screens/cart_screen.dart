import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../config/app_theme.dart';
import '../providers/cart_provider.dart';
import '../utils/formatters.dart';
import '../widgets/common.dart';
import 'checkout_screen.dart';

class CartScreen extends StatelessWidget {
  const CartScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final cart = context.watch<CartProvider>();

    return Scaffold(
      appBar: AppBar(
        title: Text('My Cart (${cart.count})'),
        actions: [
          if (!cart.isEmpty)
            TextButton(
              onPressed: () async {
                final ok = await showDialog<bool>(
                  context: context,
                  builder: (ctx) => AlertDialog(
                    title: const Text('Clear cart?'),
                    content: const Text('All items will be removed from your cart.'),
                    actions: [
                      TextButton(
                          onPressed: () => Navigator.pop(ctx, false), child: const Text('Keep')),
                      TextButton(
                          onPressed: () => Navigator.pop(ctx, true), child: const Text('Clear')),
                    ],
                  ),
                );
                if (ok == true) cart.clear();
              },
              child: const Text('Clear'),
            ),
        ],
      ),
      body: cart.isEmpty
          ? EmptyState(
              icon: Icons.shopping_bag_outlined,
              title: 'Your cart is empty',
              subtitle: 'Add some delicious food from the menu',
              action: ElevatedButton(
                  onPressed: () => Navigator.pop(context), child: const Text('Browse Menu')),
            )
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                for (final item in cart.items)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Dismissible(
                      key: ValueKey(item.food.id),
                      direction: DismissDirection.endToStart,
                      onDismissed: (_) {
                        cart.remove(item.food.id);
                        showSnack(context, '${item.food.name} removed');
                      },
                      background: Container(
                        alignment: Alignment.centerRight,
                        padding: const EdgeInsets.only(right: 20),
                        decoration: BoxDecoration(
                            color: Colors.red.shade400, borderRadius: BorderRadius.circular(16)),
                        child: const Icon(Icons.delete, color: Colors.white),
                      ),
                      child: Card(
                        child: Padding(
                          padding: const EdgeInsets.all(10),
                          child: Row(children: [
                            NetImage(item.food.imageUrl,
                                width: 70, height: 70, radius: BorderRadius.circular(12)),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(item.food.name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(fontWeight: FontWeight.w700)),
                                  const SizedBox(height: 2),
                                  Text('${money(item.food.price)} each',
                                      style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
                                  const SizedBox(height: 6),
                                  Text(money(item.lineTotal),
                                      style: const TextStyle(
                                          color: AppColors.primary, fontWeight: FontWeight.w800)),
                                ],
                              ),
                            ),
                            QtyStepper(
                              compact: true,
                              qty: item.qty,
                              onAdd: () => cart.increment(item.food.id),
                              onRemove: () => cart.decrement(item.food.id),
                            ),
                          ]),
                        ),
                      ),
                    ),
                  ),
                const SizedBox(height: 6),
                SectionCard(
                  child: Column(children: [
                    BillRow('Subtotal', cart.subtotal, bold: true),
                    const SizedBox(height: 4),
                    Row(children: [
                      Icon(Icons.timer_outlined, size: 16, color: Colors.grey.shade600),
                      const SizedBox(width: 4),
                      Text('Kitchen prep time ~${cart.maxPrepTime} min',
                          style: TextStyle(color: Colors.grey.shade600, fontSize: 13)),
                    ]),
                    const SizedBox(height: 4),
                    Text('Delivery fee, tax and discounts are applied at checkout.',
                        style: TextStyle(color: Colors.grey.shade600, fontSize: 12)),
                  ]),
                ),
              ],
            ),
      bottomNavigationBar: cart.isEmpty
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                child: SizedBox(
                  height: 54,
                  child: ElevatedButton(
                    onPressed: () => Navigator.push(
                        context, MaterialPageRoute(builder: (_) => const CheckoutScreen())),
                    child: Text('Proceed to Checkout  •  ${money(cart.subtotal)}'),
                  ),
                ),
              ),
            ),
    );
  }
}
