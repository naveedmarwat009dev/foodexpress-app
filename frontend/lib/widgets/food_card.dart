import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../config/app_theme.dart';
import '../models/food.dart';
import '../providers/cart_provider.dart';
import '../screens/food_detail_screen.dart';
import '../utils/formatters.dart';
import 'common.dart';

class FoodCard extends StatelessWidget {
  final Food food;
  final VoidCallback? onFavoriteTap;

  const FoodCard({super.key, required this.food, this.onFavoriteTap});

  @override
  Widget build(BuildContext context) {
    final cart = context.watch<CartProvider>();
    final qty = cart.qtyOf(food.id);

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => FoodDetailScreen(food: food)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Hero(tag: 'food-${food.id}', child: NetImage(food.imageUrl)),
                  Positioned(
                    top: 6,
                    left: 6,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.55),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        const Icon(Icons.star_rounded, size: 12, color: Colors.amber),
                        Text(' ${food.rating.toStringAsFixed(1)}',
                            style: const TextStyle(
                                color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700)),
                      ]),
                    ),
                  ),
                  if (onFavoriteTap != null)
                    Positioned(
                      top: 2,
                      right: 2,
                      child: IconButton(
                        visualDensity: VisualDensity.compact,
                        onPressed: onFavoriteTap,
                        style: IconButton.styleFrom(
                            backgroundColor: Colors.white.withValues(alpha: 0.85)),
                        icon: Icon(
                          food.isFavorite ? Icons.favorite : Icons.favorite_border,
                          size: 18,
                          color: AppColors.primary,
                        ),
                      ),
                    ),
                  if (!food.isAvailable)
                    Container(
                      color: Colors.black54,
                      alignment: Alignment.center,
                      child: const Text('Sold out',
                          style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    Icon(Icons.circle,
                        size: 9, color: food.isVeg ? AppColors.veg : Colors.red.shade700),
                    const SizedBox(width: 5),
                    Expanded(
                      child: Text(food.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                    ),
                  ]),
                  const SizedBox(height: 3),
                  Row(children: [
                    Icon(Icons.timer_outlined, size: 12, color: Colors.grey.shade600),
                    Text(' ${food.prepTimeMins} min',
                        style: TextStyle(fontSize: 11, color: Colors.grey.shade600)),
                    if (food.isSpicy) ...[
                      const SizedBox(width: 6),
                      const Icon(Icons.local_fire_department, size: 12, color: AppColors.spicy),
                    ],
                  ]),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: Text(money(food.price),
                            style: const TextStyle(
                                color: AppColors.primary,
                                fontWeight: FontWeight.w800,
                                fontSize: 14)),
                      ),
                      if (!food.isAvailable)
                        const SizedBox.shrink()
                      else if (qty == 0)
                        SizedBox(
                          height: 28,
                          child: ElevatedButton(
                            onPressed: () {
                              cart.add(food);
                              showSnack(context, '${food.name} added to cart');
                            },
                            style: ElevatedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(horizontal: 12),
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(8)),
                              textStyle: const TextStyle(
                                  fontSize: 12, fontWeight: FontWeight.w700),
                            ),
                            child: const Text('ADD'),
                          ),
                        )
                      else
                        QtyStepper(
                          compact: true,
                          qty: qty,
                          onAdd: () => cart.increment(food.id),
                          onRemove: () => cart.decrement(food.id),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Floating "View cart" bar shown when the cart has items.
class CartBar extends StatelessWidget {
  final VoidCallback onTap;
  const CartBar({super.key, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final cart = context.watch<CartProvider>();
    if (cart.isEmpty) return const SizedBox.shrink();
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
        child: Material(
          color: AppColors.primary,
          borderRadius: BorderRadius.circular(16),
          elevation: 6,
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
              child: Row(children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text('${cart.count}',
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(money(cart.subtotal),
                      style: const TextStyle(
                          color: Colors.white, fontWeight: FontWeight.w800, fontSize: 16)),
                ),
                const Text('View Cart',
                    style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
                const SizedBox(width: 6),
                const Icon(Icons.arrow_forward_rounded, color: Colors.white, size: 20),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
