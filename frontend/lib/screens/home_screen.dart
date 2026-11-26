import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../config/app_theme.dart';
import '../models/app_config.dart';
import '../models/food.dart';
import '../providers/auth_provider.dart';
import '../providers/cart_provider.dart';
import '../services/api_service.dart';
import '../utils/formatters.dart';
import '../widgets/common.dart';
import '../widgets/food_card.dart';
import 'cart_screen.dart';

const _sorts = {
  'popular': 'Most popular',
  'rating': 'Top rated',
  'price_asc': 'Price: low to high',
  'price_desc': 'Price: high to low',
  'prep_time': 'Fastest prep',
};

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _api = ApiService.instance;
  final _searchCtrl = TextEditingController();
  Timer? _debounce;

  List<Category> _categories = [];
  List<Coupon> _coupons = [];
  List<Food> _foods = [];
  int _total = 0;
  String _category = 'All';
  String _sort = 'popular';
  bool _vegOnly = false;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadMeta();
    _loadFoods();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadMeta() async {
    try {
      final results = await Future.wait([_api.categories(), _api.coupons()]);
      if (!mounted) return;
      setState(() {
        _categories = results[0] as List<Category>;
        _coupons = results[1] as List<Coupon>;
      });
    } catch (_) {/* menu load shows the error */}
  }

  Future<void> _loadFoods() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final page = await _api.foods(
        category: _category,
        search: _searchCtrl.text,
        sort: _sort,
        vegOnly: _vegOnly,
      );
      if (!mounted) return;
      setState(() {
        _foods = page.items;
        _total = page.total;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  void _onSearchChanged(String _) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), _loadFoods);
    setState(() {}); // update clear button
  }

  Future<void> _toggleFavorite(Food food) async {
    final before = food.isFavorite;
    setState(() => food.isFavorite = !before);
    try {
      final now = await _api.toggleFavorite(food.id);
      if (mounted) setState(() => food.isFavorite = now);
    } catch (e) {
      if (!mounted) return;
      setState(() => food.isFavorite = before);
      showSnack(context, e.toString(), error: true);
    }
  }

  void _openCart() =>
      Navigator.push(context, MaterialPageRoute(builder: (_) => const CartScreen()));

  String get _greeting {
    final h = DateTime.now().hour;
    if (h < 12) return 'Good morning';
    if (h < 17) return 'Good afternoon';
    return 'Good evening';
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().user;
    final cartCount = context.watch<CartProvider>().count;

    return Scaffold(
      bottomNavigationBar: CartBar(onTap: _openCart),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () async {
            await Future.wait([_loadMeta(), _loadFoods()]);
          },
          child: CustomScrollView(
            slivers: [
              // ---------- Header ----------
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 8, 6),
                  child: Row(children: [
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('$_greeting, ${user?.name.split(' ').first ?? 'there'} 👋',
                            style: TextStyle(color: Colors.grey.shade600, fontSize: 13)),
                        const Text('What would you like to eat?',
                            style: TextStyle(fontSize: 21, fontWeight: FontWeight.w800)),
                      ]),
                    ),
                    IconButton(
                      onPressed: _openCart,
                      icon: Badge(
                        isLabelVisible: cartCount > 0,
                        label: Text('$cartCount'),
                        backgroundColor: AppColors.primary,
                        child: const Icon(Icons.shopping_bag_outlined, size: 28),
                      ),
                    ),
                  ]),
                ),
              ),
              // ---------- Search ----------
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                  child: TextField(
                    controller: _searchCtrl,
                    onChanged: _onSearchChanged,
                    textInputAction: TextInputAction.search,
                    decoration: InputDecoration(
                      hintText: 'Search biryani, pizza, burgers…',
                      prefixIcon: const Icon(Icons.search),
                      suffixIcon: _searchCtrl.text.isEmpty
                          ? null
                          : IconButton(
                              icon: const Icon(Icons.close),
                              onPressed: () {
                                _searchCtrl.clear();
                                _loadFoods();
                                setState(() {});
                              },
                            ),
                    ),
                  ),
                ),
              ),
              // ---------- Promo banner ----------
              if (_coupons.isNotEmpty)
                SliverToBoxAdapter(
                  child: SizedBox(
                    height: 96,
                    child: ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
                      scrollDirection: Axis.horizontal,
                      itemCount: _coupons.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 10),
                      itemBuilder: (_, i) => _PromoCard(coupon: _coupons[i], index: i),
                    ),
                  ),
                ),
              // ---------- Categories ----------
              SliverToBoxAdapter(
                child: SizedBox(
                  height: 54,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
                    children: [
                      _categoryChip('All', '🍽️'),
                      for (final c in _categories) _categoryChip(c.name, c.icon),
                    ],
                  ),
                ),
              ),
              // ---------- Sort / filter row ----------
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 8, 0),
                  child: Row(children: [
                    Text(_loading ? 'Loading…' : '$_total dishes',
                        style: const TextStyle(fontWeight: FontWeight.w700)),
                    const Spacer(),
                    FilterChip(
                      label: const Text('Veg'),
                      avatar: const Icon(Icons.eco, size: 16, color: AppColors.veg),
                      selected: _vegOnly,
                      onSelected: (v) {
                        setState(() => _vegOnly = v);
                        _loadFoods();
                      },
                    ),
                    PopupMenuButton<String>(
                      tooltip: 'Sort',
                      initialValue: _sort,
                      onSelected: (v) {
                        setState(() => _sort = v);
                        _loadFoods();
                      },
                      itemBuilder: (_) => _sorts.entries
                          .map((e) => PopupMenuItem(value: e.key, child: Text(e.value)))
                          .toList(),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                        child: Row(children: [
                          const Icon(Icons.sort, size: 20),
                          const SizedBox(width: 4),
                          Text(_sorts[_sort]!, style: const TextStyle(fontSize: 13)),
                        ]),
                      ),
                    ),
                  ]),
                ),
              ),
              // ---------- Grid ----------
              if (_loading)
                const SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (_error != null)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: ErrorRetry(message: _error!, onRetry: _loadFoods),
                )
              else if (_foods.isEmpty)
                const SliverFillRemaining(
                  hasScrollBody: false,
                  child: EmptyState(
                    icon: Icons.search_off,
                    title: 'No dishes found',
                    subtitle: 'Try a different search or category',
                  ),
                )
              else
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 24),
                  sliver: SliverGrid(
                    gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                      maxCrossAxisExtent: 230,
                      mainAxisSpacing: 12,
                      crossAxisSpacing: 12,
                      childAspectRatio: 0.70,
                    ),
                    delegate: SliverChildBuilderDelegate(
                      (_, i) => FoodCard(
                        food: _foods[i],
                        onFavoriteTap: () => _toggleFavorite(_foods[i]),
                      ),
                      childCount: _foods.length,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _categoryChip(String name, String icon) {
    final selected = _category == name;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        label: Text('$icon  $name'),
        selected: selected,
        showCheckmark: false,
        selectedColor: AppColors.primary,
        labelStyle: TextStyle(
          color: selected ? Colors.white : null,
          fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
        ),
        onSelected: (_) {
          setState(() => _category = name);
          _loadFoods();
        },
      ),
    );
  }
}

class _PromoCard extends StatelessWidget {
  final Coupon coupon;
  final int index;
  const _PromoCard({required this.coupon, required this.index});

  static const _gradients = [
    [Color(0xFFD70F64), Color(0xFFFF6B9A)],
    [Color(0xFF5B3CC4), Color(0xFF8E6CFF)],
    [Color(0xFFEF6C00), Color(0xFFFFA040)],
  ];

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 260,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        gradient: LinearGradient(colors: _gradients[index % _gradients.length]),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(children: [
        const Icon(Icons.local_offer, color: Colors.white, size: 30),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Use code ${coupon.code}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      color: Colors.white, fontWeight: FontWeight.w900, fontSize: 15)),
              const SizedBox(height: 2),
              Text(coupon.description,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white, fontSize: 12)),
            ],
          ),
        ),
      ]),
    );
  }
}
