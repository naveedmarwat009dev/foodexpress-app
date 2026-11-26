import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/user.dart';
import '../services/api_service.dart';

enum AuthStatus { unknown, signedOut, signedIn }

class AuthProvider extends ChangeNotifier {
  static const _tokenKey = 'auth_token';
  final _api = ApiService.instance;

  AuthStatus status = AuthStatus.unknown;
  User? user;

  bool get isAdmin => user?.isAdmin ?? false;

  /// Restores a saved session on app start.
  Future<void> bootstrap() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString(_tokenKey);
    if (saved == null) {
      status = AuthStatus.signedOut;
      notifyListeners();
      return;
    }
    _api.token = saved;
    try {
      user = await _api.me();
      status = AuthStatus.signedIn;
    } on ApiException catch (e) {
      if (e.isUnauthorized) await prefs.remove(_tokenKey);
      _api.token = e.isUnauthorized ? null : saved;
      status = AuthStatus.signedOut;
    }
    notifyListeners();
  }

  Future<void> _saveSession(String token, User u) async {
    _api.token = token;
    user = u;
    status = AuthStatus.signedIn;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_tokenKey, token);
    notifyListeners();
  }

  Future<void> login(String email, String password) async {
    final (token, u) = await _api.login(email, password);
    await _saveSession(token, u);
  }

  Future<void> register(String name, String email, String password, String? phone) async {
    final (token, u) = await _api.register(name, email, password, phone);
    await _saveSession(token, u);
  }

  Future<void> updateProfile({String? name, String? phone}) async {
    user = await _api.updateProfile(name: name, phone: phone);
    notifyListeners();
  }

  Future<void> logout() async {
    _api.token = null;
    user = null;
    status = AuthStatus.signedOut;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_tokenKey);
    notifyListeners();
  }
}
