import 'dart:convert';
import 'package:flutter/material.dart';
import '../models/user_model.dart';
import '../services/api_service.dart';

class AuthProvider with ChangeNotifier {
  User? _currentUser;
  dynamic _userProfile; // Student or Teacher profile map
  bool _isLoading = false;
  String? _errorMessage;

  User? get currentUser => _currentUser;
  dynamic get userProfile => _userProfile;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  bool get isAuthenticated => _currentUser != null;

  AuthProvider() {
    tryAutoLogin();
  }

  Future<void> tryAutoLogin() async {
    _isLoading = true;
    notifyListeners();

    try {
      final token = await ApiService.getToken();
      if (token != null) {
        final response = await ApiService.get('/dashboard');
        if (response.statusCode == 200) {
          final data = jsonDecode(response.body);
          
          // Re-populate currentUser based on backend response role
          // Since /dashboard returns role details, we can extract it
          final roleString = data['role'] ?? 'STUDENT';
          _currentUser = User(
            id: '', 
            email: roleString == 'STUDENT' ? 'student@edupulse.com' : roleString == 'TEACHER' ? 'teacher@edupulse.com' : 'admin@edupulse.com', 
            role: roleString
          );
          _userProfile = data['profile'];
        } else {
          // Token expired or invalid
          await ApiService.clearToken();
          _currentUser = null;
          _userProfile = null;
        }
      }
    } catch (e) {
      debugPrint('Auto-login error: $e');
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> login(String email, String password) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final response = await ApiService.post('/auth/login', {
        'email': email,
        'password': password,
      });

      final data = jsonDecode(response.body);

      if (response.statusCode == 200) {
        await ApiService.saveToken(data['token']);
        _currentUser = User.fromJson(data['user']);
        _userProfile = data['profile'];
        _isLoading = false;
        notifyListeners();
        return true;
      } else {
        _errorMessage = data['message'] ?? 'Login failed';
        _isLoading = false;
        notifyListeners();
        return false;
      }
    } catch (e) {
      debugPrint('AuthProvider.login Exception: $e');
      _errorMessage = 'Connection refused. Please check if backend is running.';
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }

  Future<bool> register({
    required String email,
    required String password,
    required String role,
    required String name,
    String? gradeClass,
    String? parentsEmail,
    String? subject,
  }) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final response = await ApiService.post('/auth/register', {
        'email': email,
        'password': password,
        'role': role,
        'name': name,
        'gradeClass': gradeClass,
        'parentsEmail': parentsEmail,
        'subject': subject,
      });

      final data = jsonDecode(response.body);

      if (response.statusCode == 201) {
        _isLoading = false;
        notifyListeners();
        // Prompt user to login now
        return true;
      } else {
        _errorMessage = data['message'] ?? 'Registration failed';
        _isLoading = false;
        notifyListeners();
        return false;
      }
    } catch (e) {
      debugPrint('AuthProvider.register Exception: $e');
      _errorMessage = 'Connection refused. Please check if backend is running.';
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }

  Future<void> logout() async {
    await ApiService.clearToken();
    _currentUser = null;
    _userProfile = null;
    notifyListeners();
  }
}
