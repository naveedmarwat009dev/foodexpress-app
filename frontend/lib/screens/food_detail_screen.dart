import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../config/app_theme.dart';
import '../models/food.dart';
import '../providers/cart_provider.dart';
import '../services/api_service.dart';
import '../utils/formatters.dart';
import '../widgets/common.dart';

class FoodDetailScreen extends StatefulWidget {
  final Food food;
  const FoodDetailScreen({super.key, required this.food});
  @override
  State<FoodDetailScreen> createState() => _FoodDetailScreenState();
}

class _FoodDetailScreenState extends State<FoodDetailScreen> {
  final _api = ApiService.instance;
  late Food _food = widget.food;
  List<Review> _reviews = [];
  bool _loadingReviews = true;
  int _qty = 1;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    try {
      final results = await Future.wait([_api.food(_food.id), _api.reviews(_food.id)]);
      if (!mounted) return;
      setState(() {
        _food = results[0] as Food;
        widget.food.isFavorite = _food.isFavorite;
        _reviews = results[1] as List<Review>;
        _loadingReviews = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loadingReviews = false);
    }
  }

  Future<void> _toggleFavorite() async {
    try {
      final fav = await _api.toggleFavorite(_food.id);
      if (!mounted) return;
      setState(() {
        _food.isFavorite = fav;
        widget.food.isFavorite = fav;
      });
      if (mounted) showSnack(context, fav ? 'Added to favorites ❤️' : 'Removed from favorites');
    } catch (e) {
      if (mounted) showSnack(context, e.toString(), error: true);
    }
  }

  Future<void> _writeReview() async {
    final submitted = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _ReviewSheet(foodId: _food.id, foodName: _food.name),
    );
    if (submitted == true) {
      _refresh();
      if (mounted) showSnack(context, 'Thanks for your review! ⭐');
    }
  }

  @override
  Widget build(BuildContext context) {
    final cart = context.watch<CartProvider>();
    final inCart = cart.qtyOf(_food.id);

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            expandedHeight: 280,
            pinned: true,
            backgroundColor: AppColors.primary,
            foregroundColor: Colors.white,
            actions: [
              IconButton(
                onPressed: _toggleFavorite,
                icon: Icon(_food.isFavorite ? Icons.favorite : Icons.favorite_border),
              ),
            ],
            flexibleSpace: FlexibleSpaceBar(
              background: Hero(tag: 'food-${_food.id}', child: NetImage(_food.imageUrl)),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(spacing: 6, runSpacing: 6, children: [
                    TagChip(_food.category, color: Colors.blueGrey),
                    TagChip(_food.isVeg ? 'Veg' : 'Non-veg',
                        color: _food.isVeg ? AppColors.veg : Colors.red.shade700,
                        icon: Icons.circle),
                    if (_food.isSpicy)
                      const TagChip('Spicy',
                          color: AppColors.spicy, icon: Icons.local_fire_department),
                    if (!_food.isAvailable) const TagChip('Sold out', color: Colors.red),
                  ]),
                  const SizedBox(height: 10),
                  Text(_food.name,
                      style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w900)),
                  const SizedBox(height: 8),
                  Row(children: [
                    Text(money(_food.price),
                        style: const TextStyle(
                            fontSize: 22, fontWeight: FontWeight.w900, color: AppColors.primary)),
                    const Spacer(),
                    StarRating(_food.rating, size: 18),
                    Text(' ${_food.rating.toStringAsFixed(1)} (${_food.reviewCount})',
                        style: TextStyle(color: Colors.grey.shade600)),
                  ]),
                  const SizedBox(height: 14),
                  Row(children: [
                    _infoTile(Icons.timer_outlined, '${_food.prepTimeMins} min', 'Prep time'),
                    const SizedBox(width: 10),
                    _infoTile(Icons.star_rounded, _food.rating.toStringAsFixed(1), 'Rating'),
                    const SizedBox(width: 10),
                    _infoTile(Icons.people_alt_outlined, '${_food.reviewCount}', 'Reviews'),
                  ]),
                  const SizedBox(height: 16),
                  SectionCard(
                    title: 'Description',
                    child: Text(
                      _food.description.isEmpty
                          ? 'Delicious ${_food.name} prepared with fresh ingredients.'
                          : _food.description,
                      style: TextStyle(color: Colors.grey.shade600, height: 1.5),
                    ),
                  ),
                  const SizedBox(height: 14),
                  SectionCard(
                    title: 'Customer Reviews',
                    trailing: TextButton.icon(
                      onPressed: _writeReview,
                      icon: const Icon(Icons.rate_review_outlined, size: 18),
                      label: const Text('Write'),
                    ),
                    child: _loadingReviews
                        ? const Center(
                            child: Padding(
                                padding: EdgeInsets.all(12), child: CircularProgressIndicator()))
                        : _reviews.isEmpty
                            ? Text('No written reviews yet — be the first!',
                                style: TextStyle(color: Colors.grey.shade600))
                            : Column(children: _reviews.map(_reviewTile).toList()),
                  ),
                  const SizedBox(height: 100),
                ],
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: !_food.isAvailable
          ? null
          : SafeArea(
              child: Container(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
                decoration: BoxDecoration(
                  color: Theme.of(context).cardTheme.color,
                  boxShadow: [
                    BoxShadow(color: Colors.black.withValues(alpha: 0.08), blurRadius: 12)
                  ],
                ),
                child: Row(children: [
                  QtyStepper(
                    qty: _qty,
                    onAdd: () => setState(() => _qty = (_qty + 1).clamp(1, 50)),
                    onRemove: () => setState(() => _qty = (_qty - 1).clamp(1, 50)),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: SizedBox(
                      height: 50,
                      child: ElevatedButton(
                        onPressed: () {
                          cart.add(_food, qty: _qty);
                          showSnack(context, '$_qty × ${_food.name} added to cart');
                          Navigator.pop(context);
                        },
                        child: Text(
                            'Add ${money(_food.price * _qty)}${inCart > 0 ? '  ($inCart in cart)' : ''}'),
                      ),
                    ),
                  ),
                ]),
              ),
            ),
    );
  }

  Widget _infoTile(IconData icon, String value, String label) => Expanded(
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            color: AppColors.primary.withValues(alpha: 0.06),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(children: [
            Icon(icon, color: AppColors.primary, size: 20),
            const SizedBox(height: 4),
            Text(value, style: const TextStyle(fontWeight: FontWeight.w800)),
            Text(label, style: TextStyle(fontSize: 11, color: Colors.grey.shade600)),
          ]),
        ),
      );

  Widget _reviewTile(Review r) => Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          CircleAvatar(
            radius: 16,
            backgroundColor: AppColors.primaryLight,
            child: Text(r.userName.isEmpty ? '?' : r.userName[0].toUpperCase(),
                style: const TextStyle(color: AppColors.primary, fontWeight: FontWeight.w800)),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Flexible(
                  child: Text(r.userName,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w700)),
                ),
                if (r.verified) ...[
                  const SizedBox(width: 6),
                  const TagChip('Verified order', color: AppColors.success, icon: Icons.verified),
                ],
              ]),
              const SizedBox(height: 2),
              Row(children: [
                StarRating(r.rating.toDouble(), size: 13),
                const SizedBox(width: 6),
                Text(formatDateTime(parseServerTime(r.createdAt)),
                    style: TextStyle(fontSize: 11, color: Colors.grey.shade600)),
              ]),
              if (r.comment.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(r.comment, style: TextStyle(color: Colors.grey.shade700)),
              ],
            ]),
          ),
        ]),
      );
}

class _ReviewSheet extends StatefulWidget {
  final int foodId;
  final String foodName;
  const _ReviewSheet({required this.foodId, required this.foodName});
  @override
  State<_ReviewSheet> createState() => _ReviewSheetState();
}

class _ReviewSheetState extends State<_ReviewSheet> {
  int _rating = 5;
  final _comment = TextEditingController();
  bool _sending = false;

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() => _sending = true);
    try {
      await ApiService.instance.addReview(widget.foodId, _rating, _comment.text.trim());
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() => _sending = false);
        showSnack(context, e.toString(), error: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, MediaQuery.of(context).viewInsets.bottom + 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Rate ${widget.foodName}',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List.generate(
              5,
              (i) => IconButton(
                iconSize: 36,
                onPressed: () => setState(() => _rating = i + 1),
                icon: Icon(i < _rating ? Icons.star_rounded : Icons.star_outline_rounded,
                    color: Colors.amber),
              ),
            ),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _comment,
            maxLines: 3,
            maxLength: 500,
            decoration: const InputDecoration(hintText: 'Tell others what you liked (optional)'),
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 50,
            child: ElevatedButton(
              onPressed: _sending ? null : _submit,
              child: Text(_sending ? 'Submitting…' : 'Submit Review'),
            ),
          ),
        ],
      ),
    );
  }
}
