import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/constants/api_constants.dart';
import '../../core/services/api_service.dart';

class AuthProvider extends ChangeNotifier {
  String? _token;
  Map<String, dynamic>? _user;
  bool _isInitialized = false;

  String? get token => _token;
  Map<String, dynamic>? get user => _user;
  bool get isAuthenticated => _token != null && _token!.isNotEmpty;
  bool get isInitialized => _isInitialized;
  String get userRole => _user?['role']?.toString() ?? 'Staff';

  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    _token = prefs.getString('token');
    final userStr = prefs.getString('user');
    if (userStr != null) {
      _user = jsonDecode(userStr) as Map<String, dynamic>;
    }
    _isInitialized = true;
    notifyListeners();
  }

  Future<String?> login(String username, String password, bool remember) async {
    try {
      final res = await ApiService().dio.post(
        ApiConstants.login,
        data: {
          'username': username.trim(),
          'password': password,
          'remember': remember,
        },
      );

      _token = res.data['token'] as String?;
      _user = res.data['user'] as Map<String, dynamic>?;

      final prefs = await SharedPreferences.getInstance();
      if (_token != null) await prefs.setString('token', _token!);
      await prefs.setInt('mpm_last_active_ms', DateTime.now().millisecondsSinceEpoch);
      if (_user != null) await prefs.setString('user', jsonEncode(_user));

      notifyListeners();
      return null; // sukses
    } on DioException catch (e) {
      return e.response?.data?['error']?.toString() ??
          'Gagal terhubung ke server';
    }
  }

  Future<void> logout() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('token');
    await prefs.remove('mpm_last_active_ms');
    await prefs.remove('user');
    _token = null;
    _user = null;
    notifyListeners();
  }

  bool canAction(String action, String moduleName) {
    final rolePerms = _user?['role_permissions'];
    if (rolePerms == null || rolePerms is! Map || rolePerms.isEmpty) {
      return true;
    }
    final roleData = rolePerms[userRole];
    if (roleData is Map && roleData[moduleName] is List) {
      return (roleData[moduleName] as List).contains(action);
    }
    return false;
  }
}