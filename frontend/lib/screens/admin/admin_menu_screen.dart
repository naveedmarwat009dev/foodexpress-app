import 'package:flutter/material.dart';

import '../../config/app_theme.dart';
import '../../models/food.dart';
import '../../services/api_service.dart';
import '../../utils/formatters.dart';
import '../../widgets/common.dart';
import 'food_form_screen.dart';

class AdminMenuScreen extends StatefulWidget {
  const AdminMenuScreen({super.key});
  @override
  State<AdminMenuScreen> createState() => _AdminMenuScreenState();
}

class _AdminMenuScreenState extends State<AdminMenuScreen> {
  final _api = ApiService.instance;
  List<Food>? _foods;
  String? _error;
  String _search = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final page = await _api.foods(includeUnavailable: true, sort: 'newest');
      if (!mounted) return;
      setState(() {
        _foods = page.items;
        _error = null;
      });
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    }
  }

  Future<void> _openForm([Food? food]) async {
    final changed = await Navigator.push<bool>(
        context, MaterialPageRoute(builder: (_) => FoodFormScreen(food: food)));
    if (changed == true) _load();
  }

  Future<void> _toggleAvailability(Food f, bool available) async {
    final body = f.toUpsertJson()..['is_available'] = available;
    try {
      await _api.adminUpdateFood(f.id, body);
      _load();
    } catch (e) {
      if (mounted) showSnack(context, e.toString(), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final foods = _foods
        ?.where((f) =>
            _search.isEmpty ||
            f.name.toLowerCase().contains(_search) ||
            f.category.toLowerCase().contains(_search))
        .toList();

    return Scaffold(
      appBar: AppBar(title: const Text('Manage Menu')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openForm(),
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add),
        label: const Text('Add dish'),
      ),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
          child: TextField(
            decoration: const InputDecoration(
                hintText: 'Search menu…', prefixIcon: Icon(Icons.search)),
            onChanged: (v) => setState(() => _search = v.trim().toLowerCase()),
          ),
        ),
        Expanded(
          child: foods == null
              ? (_error != null
                  ? ErrorRetry(message: _error!, onRetry: _load)
                  : const Center(child: CircularProgressIndicator()))
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView.separated(
                    padding: const EdgeInsets.fromLTRB(12, 8, 12, 90),
                    itemCount: foods.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (_, i) {
                      final f = foods[i];
                      return Card(
                        child: ListTile(
                          contentPadding: const EdgeInsets.fromLTRB(10, 6, 4, 6),
                          leading: NetImage(f.imageUrl,
                              width: 56, height: 56, radius: BorderRadius.circular(10)),
                          title: Text(f.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                decoration: f.isAvailable ? null : TextDecoration.lineThrough,
                              )),
                          subtitle: Text('${f.category} • ${money(f.price)} • ⭐ ${f.rating}'),
                          onTap: () => _openForm(f),
                          trailing: Switch(
                            value: f.isAvailable,
                            onChanged: (v) => _toggleAvailability(f, v),
                          ),
                        ),
                      );
                    },
                  ),
                ),
        ),
      ]),
    );
  }
}
