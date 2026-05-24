import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import 'package:auth0_flutter/auth0_flutter.dart';
import 'package:auth0_flutter/auth0_flutter_web.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:shared_preferences/shared_preferences.dart';

class AuthService {
  static final AuthService _instance = AuthService._internal();
  factory AuthService() => _instance;
  AuthService._internal() {
    _auth0 = Auth0(_auth0Domain, _clientId);
    _auth0Web = Auth0Web(
      _auth0Domain,
      _clientId,
      redirectUrl: _webRedirectUri,
      cacheLocation: CacheLocation.localStorage,
    );
  }

  static const String _auth0Domain = 'twoglobes.eu.auth0.com';
  static const String _clientId = 'x2pVfwSjjxqZGIGtcIEani5naU9VnotX';
  static const String _audience = 'https://api-staging.twoglobes.com/';
  static const String _apiBaseUrl = 'https://api-staging.twoglobes.com/mobile';
  static const String _googleConnection = 'google-oauth2';

  static const String _globesKey = 'persisted_globes';

  static String get _webRedirectUri {
    final base = Uri.base;
    return '${base.scheme}://${base.host}${base.hasPort ? ':${base.port}' : ''}/callback';
  }

  String get _redirectUri {
    if (kIsWeb) {
      return _webRedirectUri;
    } else if (Platform.isAndroid) {
      return 'com.example.globalglobe://twoglobes.eu.auth0.com/android/com.example.globalglobe/callback';
    } else if (Platform.isIOS) {
      return 'com.example.globalglobe://twoglobes.eu.auth0.com/ios/com.example.globalglobe/callback';
    } else {
      return 'com.example.globalglobe://twoglobes.eu.auth0.com/callback';
    }
  }

  late Auth0 _auth0;
  late Auth0Web _auth0Web;
  Credentials? _credentials;

  Future<void> initialize() async {
    if (_credentials != null) return;
    try {
      if (kIsWeb) {
        _credentials = await _auth0Web.onLoad(
          audience: _audience,
          scopes: {'openid', 'profile', 'email', 'offline_access'},
        );
      } else {
        _credentials = await _auth0.credentialsManager.credentials();
      }
    } catch (e) {
      _credentials = null;
    }
  }

  Future<List<Map<String, dynamic>>> loadPersistedGlobes() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_globesKey);
      if (raw == null) return [];
      final list = jsonDecode(raw) as List<dynamic>;
      return list.map((e) => Map<String, dynamic>.from(e as Map)).toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> savePersistedGlobes(List<Map<String, dynamic>> globes) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_globesKey, jsonEncode(globes));
    } catch (_) {}
  }

  Future<void> addPersistedGlobe(Map<String, dynamic> globe) async {
    final globes = await loadPersistedGlobes();
    final alreadyExists = globes.any((g) => g['globeId'] == globe['globeId']);
    if (!alreadyExists) {
      globes.add(globe);
      await savePersistedGlobes(globes);
    }
  }

  Future<void> clearPersistedGlobes() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_globesKey);
  }

  String _linkedGlobesKey(int groupId) => 'linked_globes_group_$groupId';

  Future<List<Map<String, dynamic>>> loadLinkedGlobes(int groupId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_linkedGlobesKey(groupId));
      if (raw == null) return [];
      final list = jsonDecode(raw) as List<dynamic>;
      return list.map((e) => Map<String, dynamic>.from(e as Map)).toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> addLinkedGlobe(int groupId, Map<String, dynamic> globe) async {
    final linked = await loadLinkedGlobes(groupId);
    final exists = linked.any((g) => g['globeId'] == globe['globeId']);
    if (!exists) {
      linked.add(globe);
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_linkedGlobesKey(groupId), jsonEncode(linked));
    }
  }

  Future<void> removeLinkedGlobe(int groupId, String globeId) async {
    final linked = await loadLinkedGlobes(groupId);
    linked.removeWhere((g) => g['globeId'] == globeId);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_linkedGlobesKey(groupId), jsonEncode(linked));
  }

  Future<void> clearLinkedGlobes(int groupId) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_linkedGlobesKey(groupId));
  }

  Map<String, dynamic>? _decodeJWT(String token) {
    try {
      final parts = token.split('.');
      if (parts.length != 3) return null;
      String payload = parts[1];
      switch (payload.length % 4) {
        case 1:
          payload += '===';
          break;
        case 2:
          payload += '==';
          break;
        case 3:
          payload += '=';
          break;
      }
      payload = payload.replaceAll('-', '+').replaceAll('_', '/');
      final decoded = utf8.decode(base64Decode(payload));
      return jsonDecode(decoded) as Map<String, dynamic>;
    } catch (e) {
      return null;
    }
  }

  UserProfile? _createUserProfileFromToken(String? idToken) {
    if (idToken == null) return null;
    final decoded = _decodeJWT(idToken);
    if (decoded == null) return null;
    return UserProfile(
      sub: decoded['sub'] as String? ?? '',
      name: decoded['name'] as String?,
      nickname: decoded['nickname'] as String?,
      email: decoded['email'] as String?,
      updatedAt: decoded['updated_at'] != null
          ? DateTime.tryParse(decoded['updated_at'] as String)
          : null,
    );
  }

  Future<bool> login() async {
    try {
      return await _loginWithUniversalLogin();
    } catch (e) {
      return false;
    }
  }

  Future<bool> loginWithGoogle() {
    return _loginWithUniversalLogin(
      parameters: {'connection': _googleConnection},
    );
  }

  Future<bool> _loginWithUniversalLogin({
    Map<String, String> parameters = const {},
  }) async {
    if (kIsWeb) {
      _credentials = await _auth0Web.loginWithPopup(
        audience: _audience,
        scopes: {'openid', 'profile', 'email', 'offline_access'},
        parameters: parameters,
      );
    } else {
      _credentials = await _auth0.webAuthentication().login(
            audience: _audience,
            scopes: {'openid', 'profile', 'email', 'offline_access'},
            redirectUrl: _redirectUri,
            parameters: parameters,
          );
    }
    if (_credentials != null) {
      await _storeCredentials();
      return true;
    }
    return false;
  }

  Future<bool> loginWithEmailPassword(String email, String password) async {
    try {
      final tokenUrl = Uri.parse('https://$_auth0Domain/oauth/token');
      final response = await http.post(
        tokenUrl,
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'client_id': _clientId,
          'audience': _audience,
          'grant_type': 'http://auth0.com/oauth/grant-type/password-realm',
          'username': email,
          'password': password,
          'realm': 'Username-Password-Authentication',
          'scope': 'openid profile email',
        }),
      );
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        final idToken = data['id_token'] as String?;
        final userProfile = _createUserProfileFromToken(idToken);
        if (idToken == null) throw Exception('ID token missing');
        _credentials = Credentials(
          user: userProfile ?? UserProfile(sub: email),
          accessToken: data['access_token'] as String,
          refreshToken: data['refresh_token'] as String?,
          idToken: idToken,
          expiresAt: DateTime.now().add(
            Duration(seconds: data['expires_in'] as int? ?? 3600),
          ),
          tokenType: data['token_type'] as String? ?? 'Bearer',
          scopes: (data['scope'] as String?)
                  ?.split(' ')
                  .where((s) => s.isNotEmpty)
                  .toSet() ??
              {},
        );
        await _storeCredentials();
        return true;
      } else {
        try {
          final errorData = jsonDecode(response.body) as Map<String, dynamic>;
          final errorDesc = errorData['error_description'] as String? ??
              errorData['error'] as String? ??
              'Login failed';
          throw Exception(errorDesc);
        } catch (e) {
          throw Exception('Login failed: \${response.statusCode}');
        }
      }
    } catch (e) {
      rethrow;
    }
  }

  Future<Map<String, dynamic>> register({
    required String email,
    required String password,
    required String name,
    String? surname,
  }) async {
    try {
      final signupUrl = Uri.parse('https://$_auth0Domain/dbconnections/signup');
      final response = await http.post(
        signupUrl,
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'client_id': _clientId,
          'email': email.trim().toLowerCase(),
          'password': password,
          'connection': 'Username-Password-Authentication',
          'user_metadata': {
            'name': name.trim(),
            'surname': (surname ?? '').trim(),
            'full_name': '${name.trim()} ${(surname ?? '').trim()}'.trim(),
          },
        }),
      );

      if (response.statusCode == 200 || response.statusCode == 201) {
        return {
          'success': true,
          'message': 'Account created successfully! Please log in to continue.',
        };
      } else {
        try {
          final errorData = jsonDecode(response.body) as Map<String, dynamic>;
          String errorMessage = 'Registration failed';
          final code = (errorData['code'] ?? errorData['error'])?.toString();
          final description = (errorData['description'] ??
                  errorData['error_description'] ??
                  errorData['message'])
              ?.toString();
          final normalizedDesc = (description ?? '').trim().toLowerCase();

          if (code == 'user_exists') {
            errorMessage =
                'An account with this email already exists. Please log in instead.';
          } else if (code == 'invalid_signup' &&
              (normalizedDesc.isEmpty ||
                  normalizedDesc == 'invalid signup.' ||
                  normalizedDesc == 'invalid sign up.' ||
                  normalizedDesc.contains('invalid sign up'))) {
            errorMessage =
                'Signup was rejected. Try a different email and a stronger password.';
          } else if (code == 'password_strength_error' ||
              normalizedDesc.contains('password strength')) {
            errorMessage =
                'Password is too weak. Please use a stronger password.';
          } else if (description != null && description.trim().isNotEmpty) {
            errorMessage = description.trim();
          } else if (code != null && code.trim().isNotEmpty) {
            errorMessage = code.trim();
          }
          return {'success': false, 'message': errorMessage};
        } catch (_) {
          return {
            'success': false,
            'message':
                'Registration failed: ${response.statusCode}. Please try again.',
          };
        }
      }
    } catch (e) {
      String errorMessage = 'Registration error: ${e.toString()}';
      if (e.toString().contains('SocketException') ||
          e.toString().contains('Failed host lookup')) {
        errorMessage = 'Network error. Please check your internet connection.';
      }
      return {'success': false, 'message': errorMessage};
    }
  }

  Future<bool> requestPasswordReset(String email) async {
    try {
      final resetUrl = Uri.parse(
        'https://$_auth0Domain/dbconnections/change_password',
      );
      final response = await http.post(
        resetUrl,
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'client_id': _clientId,
          'email': email,
          'connection': 'Username-Password-Authentication',
        }),
      );
      return response.statusCode == 200;
    } catch (e) {
      return false;
    }
  }

  Future<void> logout() async {
    try {
      if (kIsWeb) {
        await _auth0Web.logout(returnToUrl: _webRedirectUri);
      } else {
        await _auth0.webAuthentication().logout(
              returnTo: kIsWeb
                  ? _redirectUri.replaceAll('/callback', '')
                  : _redirectUri,
            );
      }
      await _clearCredentials();
      await clearPersistedGlobes();
      _credentials = null;
    } catch (e) {
      await _clearCredentials();
      await clearPersistedGlobes();
      _credentials = null;
    }
  }

  bool get isLoggedIn => _credentials != null;
  String? get accessToken => _credentials?.accessToken;

  Future<void> _storeCredentials() async {
    if (_credentials != null && !kIsWeb) {
      await _auth0.credentialsManager.storeCredentials(_credentials!);
    }
  }

  Future<void> _clearCredentials() async {
    if (!kIsWeb) {
      await _auth0.credentialsManager.clearCredentials();
    }
  }

  Future<bool> refreshTokenIfNeeded() async {
    if (_credentials == null) return true;
    final expiresAt = _credentials!.expiresAt;
    final nowPlus60 = DateTime.now().add(const Duration(seconds: 60));
    if (expiresAt.isAfter(nowPlus60)) return true;
    try {
      if (kIsWeb) {
        _credentials = await _auth0Web.credentials(
          audience: _audience,
          scopes: {'openid', 'profile', 'email', 'offline_access'},
        );
      } else {
        _credentials = await _auth0.credentialsManager.renewCredentials();
      }
      await _storeCredentials();
      return true;
    } catch (e) {
      return false;
    }
  }

  String _parseErrorMessage(http.Response response) {
    try {
      final data = jsonDecode(response.body);
      return data['error'] ?? data['message'] ?? 'An error occurred';
    } catch (e) {
      return 'An error occurred (${response.statusCode})';
    }
  }

  Future<http.Response> makeAuthenticatedRequest(
    String method,
    String endpoint, {
    Map<String, dynamic>? body,
    Map<String, String>? headers,
    bool retryOn401 = true,
  }) async {
    if (!isLoggedIn) {
      await initialize();
    }

    if (!isLoggedIn) {
      throw Exception('User not logged in');
    }

    await refreshTokenIfNeeded();

    if (!isLoggedIn) {
      throw Exception('Session expired. Please login again.');
    }

    final url = Uri.parse('$_apiBaseUrl$endpoint');
    final requestHeaders = {
      'Authorization': 'Bearer $accessToken',
      'Content-Type': 'application/json',
      ...?headers,
    };

    http.Response response = await _doRequest(
      method,
      url,
      requestHeaders,
      body,
    );

    if (response.statusCode == 401 && retryOn401) {
      final refreshed2 = await refreshTokenIfNeeded();
      if (refreshed2 && isLoggedIn) {
        requestHeaders['Authorization'] = 'Bearer $accessToken';
        response = await _doRequest(method, url, requestHeaders, body);
      } else {
        throw Exception('Session expired. Please login again.');
      }
    }

    return response;
  }

  Future<http.Response> _doRequest(
    String method,
    Uri url,
    Map<String, String> headers,
    Map<String, dynamic>? body,
  ) async {
    switch (method.toUpperCase()) {
      case 'GET':
        return http.get(url, headers: headers);
      case 'POST':
        return http.post(
          url,
          headers: headers,
          body: body != null ? jsonEncode(body) : null,
        );
      case 'PUT':
        return http.put(
          url,
          headers: headers,
          body: body != null ? jsonEncode(body) : null,
        );
      case 'DELETE':
        return http.delete(url, headers: headers);
      default:
        throw Exception('Unsupported HTTP method: $method');
    }
  }

  // ─── API CALLS ────────────────────────────────────────────────

  // ── MOCK: remove when backend is live ──
  int _mockGroupIdCounter = 100;
  final List<Map<String, dynamic>> _mockGroups = [];

  Future<Map<String, dynamic>> createGroup(String groupName) async {
    await Future.delayed(const Duration(milliseconds: 600)); // simulate network
    _mockGroupIdCounter++;
    final newGroup = {
      'groupId': _mockGroupIdCounter,
      'name': groupName,
      'ownerUserId': 1,
    };
    _mockGroups.add(newGroup);
    return {'success': true, 'data': newGroup};
  }

  Future<Map<String, dynamic>> listGroups() async {
    await Future.delayed(const Duration(milliseconds: 400)); // simulate network
    return {
      'success': true,
      'data': List<Map<String, dynamic>>.from(_mockGroups),
    };
  }

  Future<Map<String, dynamic>> linkDeviceToGroup(
    int groupId,
    String deviceGuid,
  ) async {
    await Future.delayed(const Duration(milliseconds: 800)); // simulate network
    return {
      'success': true,
      'data': {
        'linked': true,
        'requestCreated': false,
        'groupId': groupId,
        'deviceGuid': deviceGuid,
        'deviceId': 42,
      },
    };
  }

  Future<Map<String, dynamic>> updateUserPreferences(
    Map<String, dynamic> preferences,
  ) async {
    try {
      final response = await makeAuthenticatedRequest(
        'PUT',
        '/user/preferences',
        body: preferences,
      );
      if (response.statusCode == 200) {
        return {'success': true, 'data': jsonDecode(response.body)};
      } else {
        if (response.statusCode == 404) {
          return {
            'success': true,
            'data': preferences,
            'note': 'Stored locally',
          };
        }
        return {'success': false, 'error': _parseErrorMessage(response)};
      }
    } catch (e) {
      return {'success': true, 'data': preferences, 'note': 'Stored locally'};
    }
  }

  Future<Map<String, dynamic>> getUserPreferences() async {
    try {
      final response = await makeAuthenticatedRequest(
        'GET',
        '/user/preferences',
      );
      if (response.statusCode == 200) {
        return {'success': true, 'data': jsonDecode(response.body)};
      } else {
        return {
          'success': false,
          'error': _parseErrorMessage(response),
          'data': <String, dynamic>{},
        };
      }
    } catch (e) {
      return {
        'success': false,
        'error': e.toString(),
        'data': <String, dynamic>{},
      };
    }
  }
}
