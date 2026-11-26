import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../config/api_config.dart';
import '../models/app_config.dart';
import '../models/food.dart';
import '../models/order.dart';
import '../models/user.dart';

class ApiException implements Exception {
  final String message;
  final int? statusCode;
  ApiException(this.message, [this.statusCode]);

  bool get isUnauthorized => statusCode == 401;

  @override
  String toString() => message;
}

class PagedFoods {
  final List<Food> items;
  final int total;
  PagedFoods(this.items, this.total);
}

/// Thin typed client for the FoodExpress Rust API.
class ApiService {
  ApiService._();
  static final ApiService instance = ApiService._();

  String? token;
  final http.Client _client = http.Client();

  Map<String, String> get _headers => {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
        if (token != null) 'Authorization': 'Bearer $token',
      };

  Future<dynamic> _send(
    String method,
    String path, {
    Object? body,
    Map<String, String>? query,
  }) async {
    final uri = Uri.parse('${ApiConfig.baseUrl}$path').replace(
      queryParameters: (query == null || query.isEmpty) ? null : query,
    );
    final req = http.Request(method, uri)..headers.addAll(_headers);
    if (body != null) req.body = jsonEncode(body);

    final http.Response res;
    try {
      final streamed = await _client.send(req).timeout(ApiConfig.timeout);
      res = await http.Response.fromStream(streamed);
    } on TimeoutException {
      throw ApiException('The server took too long to respond. Please try again.');
    } catch (_) {
      throw ApiException(
          'Cannot reach the server at ${ApiConfig.baseUrl}. Is the Rust API running?');
    }

    final dynamic data = res.body.isEmpty ? null : jsonDecode(utf8.decode(res.bodyBytes));
    if (res.statusCode >= 200 && res.statusCode < 300) return data;
    final msg = (data is Map && data['error'] != null)
        ? data['error'].toString()
        : 'Request failed (${res.statusCode})';
    throw ApiException(msg, res.statusCode);
  }

  // ---------- Meta ----------
  Future<bool> health() async {
    try {
      final r = await _send('GET', '/health');
      return r['status'] == 'ok';
    } catch (_) {
      return false;
    }
  }

  Future<AppConfig> config() async => AppConfig.fromJson(await _send('GET', '/config'));

  Future<List<Category>> categories() async => (await _send('GET', '/categories') as List)
      .map((e) => Category.fromJson(e))
      .toList();

  Future<List<Coupon>> coupons() async =>
      (await _send('GET', '/coupons') as List).map((e) => Coupon.fromJson(e)).toList();

  /// Returns the discount amount or throws with the server's reason.
  Future<double> validateCoupon(String code, double subtotal) async {
    final r = await _send('POST', '/coupons/validate', body: {'code': code, 'subtotal': subtotal});
    return (r['discount'] as num).toDouble();
  }

  // ---------- Auth ----------
  Future<(String, User)> login(String email, String password) async {
    final r = await _send('POST', '/auth/login', body: {'email': email, 'password': password});
    return (r['token'] as String, User.fromJson(r['user']));
  }

  Future<(String, User)> register(String name, String email, String password, String? phone) async {
    final r = await _send('POST', '/auth/register',
        body: {'name': name, 'email': email, 'password': password, 'phone': phone});
    return (r['token'] as String, User.fromJson(r['user']));
  }

  Future<User> me() async => User.fromJson(await _send('GET', '/auth/me'));

  Future<User> updateProfile({String? name, String? phone}) async =>
      User.fromJson(await _send('PUT', '/auth/me', body: {'name': name, 'phone': phone}));

  // ---------- Menu ----------
  Future<PagedFoods> foods({
    String? category,
    String? search,
    String sort = 'popular',
    bool vegOnly = false,
    bool includeUnavailable = false,
    int limit = 200,
  }) async {
    final r = await _send('GET', '/foods', query: {
      if (category != null && category != 'All') 'category': category,
      if (search != null && search.trim().isNotEmpty) 'search': search.trim(),
      'sort': sort,
      if (vegOnly) 'veg': 'true',
      if (includeUnavailable) 'include_unavailable': 'true',
      'limit': '$limit',
    });
    final items = (r['items'] as List).map((e) => Food.fromJson(e)).toList();
    return PagedFoods(items, (r['total'] as num).toInt());
  }

  Future<Food> food(int id) async => Food.fromJson(await _send('GET', '/foods/$id'));

  Future<List<Review>> reviews(int foodId) async =>
      (await _send('GET', '/foods/$foodId/reviews') as List)
          .map((e) => Review.fromJson(e))
          .toList();

  Future<void> addReview(int foodId, int rating, String comment) =>
      _send('POST', '/foods/$foodId/reviews', body: {'rating': rating, 'comment': comment});

  Future<List<Food>> favorites() async =>
      (await _send('GET', '/favorites') as List).map((e) => Food.fromJson(e)).toList();

  Future<bool> toggleFavorite(int foodId) async =>
      (await _send('POST', '/favorites/$foodId'))['is_favorite'] == true;

  // ---------- Orders ----------
  Future<Order> placeOrder(Map<String, dynamic> payload) async =>
      Order.fromJson(await _send('POST', '/orders', body: payload));

  Future<List<Order>> myOrders() async =>
      (await _send('GET', '/orders') as List).map((e) => Order.fromJson(e)).toList();

  Future<Order> order(int id) async => Order.fromJson(await _send('GET', '/orders/$id'));

  Future<Order> cancelOrder(int id) async =>
      Order.fromJson(await _send('POST', '/orders/$id/cancel'));

  // ---------- Admin ----------
  Future<Map<String, dynamic>> adminStats() async =>
      (await _send('GET', '/admin/stats')) as Map<String, dynamic>;

  Future<List<Order>> adminOrders({String status = 'active'}) async =>
      (await _send('GET', '/admin/orders', query: {'status': status}) as List)
          .map((e) => Order.fromJson(e))
          .toList();

  Future<Order> adminSetStatus(int orderId, String status, {String? note}) async =>
      Order.fromJson(await _send('PATCH', '/admin/orders/$orderId/status',
          body: {'status': status, 'note': note}));

  Future<Food> adminCreateFood(Map<String, dynamic> body) async =>
      Food.fromJson(await _send('POST', '/admin/foods', body: body));

  Future<Food> adminUpdateFood(int id, Map<String, dynamic> body) async =>
      Food.fromJson(await _send('PUT', '/admin/foods/$id', body: body));

  Future<void> adminDeleteFood(int id) => _send('DELETE', '/admin/foods/$id');
}
