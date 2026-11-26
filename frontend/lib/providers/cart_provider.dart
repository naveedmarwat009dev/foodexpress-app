import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/food.dart';

class CartItem {
  final Food food;
  int qty;
  CartItem(this.food, this.qty);

  double get lineTotal => food.price * qty;

  Map<String, dynamic> toJson() => {'food': food.toJson(), 'qty': qty};
  factory CartItem.fromJson(Map<String, dynamic> j) =>
      CartItem(Food.fromJson(j['food'] as Map<String, dynamic>), (j['qty'] as num).toInt());
}

/// Shopping cart, persisted locally so it survives app restarts.
class CartProvider extends ChangeNotifier {
  static const _key = 'cart_v1';
  final Map<int, CartItem> _items = {};

  List<CartItem> get items => _items.values.toList();
  bool get isEmpty => _items.isEmpty;
  int get count => _items.values.fold(0, (s, c) => s + c.qty);
  double get subtotal => _items.values.fold(0.0, (s, c) => s + c.lineTotal);
  int get maxPrepTime =>
      _items.isEmpty ? 0 : _items.values.map((c) => c.food.prepTimeMins).reduce(max);
  int qtyOf(int foodId) => _items[foodId]?.qty ?? 0;

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    if (raw == null) return;
    try {
      for (final e in jsonDecode(raw) as List) {
        final item = CartItem.fromJson(e as Map<String, dynamic>);
        _items[item.food.id] = item;
      }
      notifyListeners();
    } catch (_) {
      await prefs.remove(_key);
    }
  }

  Future<void> _persist() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, jsonEncode(_items.values.map((c) => c.toJson()).toList()));
  }

  void add(Food food, {int qty = 1}) {
    final existing = _items[food.id];
    if (existing != null) {
      existing.qty = min(existing.qty + qty, 50);
    } else {
      _items[food.id] = CartItem(food, qty);
    }
    notifyListeners();
    _persist();
  }

  void setQty(int foodId, int qty) {
    if (qty <= 0) {
      _items.remove(foodId);
    } else {
      _items[foodId]?.qty = min(qty, 50);
    }
    notifyListeners();
    _persist();
  }

  void increment(int foodId) => setQty(foodId, qtyOf(foodId) + 1);
  void decrement(int foodId) => setQty(foodId, qtyOf(foodId) - 1);
  void remove(int foodId) => setQty(foodId, 0);

  void clear() {
    _items.clear();
    notifyListeners();
    _persist();
  }
}
