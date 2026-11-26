import 'package:flutter/material.dart';

import '../models/food.dart';
import '../services/api_service.dart';
import '../utils/formatters.dart';
import '../widgets/common.dart';
import '../widgets/food_card.dart';

class FavoritesScreen extends StatefulWidget {
  const FavoritesScreen({super.key});
  @override
  State<FavoritesScreen> createState() => _FavoritesScreenState();
}

class _FavoritesScreenState extends State<FavoritesScreen> {
  final _api = ApiService.instance;
  List<Food>? _foods;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final list = await _api.favorites();
      if (!mounted) return;
      setState(() {
        _foods = list;
        _error = null;
      });
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    }
  }

  Future<void> _unfavorite(Food f) async {
    try {
      await _api.toggleFavorite(f.id);
      if (!mounted) return;
      setState(() => _foods?.removeWhere((x) => x.id == f.id));
      showSnack(context, '${f.name} removed from favorites');
    } catch (e) {
      if (mounted) showSnack(context, e.toString(), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final foods = _foods;
    Widget body;
    if (foods == null) {
      body = _error != null
          ? ErrorRetry(message: _error!, onRetry: _load)
          : const Center(child: CircularProgressIndicator());
    } else if (foods.isEmpty) {
      body = const EmptyState(
        icon: Icons.favorite_border,
        title: 'No favorites yet',
        subtitle: 'Tap the ♥ on any dish to save it here',
      );
    } else {
      body = RefreshIndicator(
        onRefresh: _load,
        child: GridView.builder(
          padding: const EdgeInsets.all(12),
          gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
            maxCrossAxisExtent: 230,
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            childAspectRatio: 0.70,
          ),
          itemCount: foods.length,
          itemBuilder: (_, i) => FoodCard(food: foods[i], onFavoriteTap: () => _unfavorite(foods[i])),
        ),
      );
    }
    return Scaffold(appBar: AppBar(title: const Text('Favorites')), body: body);
  }
}
