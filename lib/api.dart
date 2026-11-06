import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class ApiClient {
  ApiClient({String? baseUrl})
    : baseUrl = _resolveBaseUrl(
        baseUrl ?? const String.fromEnvironment('API_BASE_URL'),
      );

  String baseUrl;
  final String apiType = const String.fromEnvironment(
    'API_TYPE',
    defaultValue: 'h5',
  );
  static const _configuredUniacid = String.fromEnvironment(
    'UNIACID',
    defaultValue: '',
  );
  static const module = 'yb_wm_v3';

  String _uniacid(SharedPreferences prefs) {
    final saved = prefs.getString('uniacid')?.trim() ?? '';
    return saved.isEmpty ? _configuredUniacid : saved;
  }

  String _baseUrl(SharedPreferences prefs) {
    final saved = prefs.getString('apiBaseUrl')?.trim() ?? '';
    if (saved.isNotEmpty) return saved.replaceAll(RegExp(r'/+$'), '');
    return baseUrl;
  }

  static String _resolveBaseUrl(String configured) {
    var value = configured.trim();
    if (value.isEmpty && kIsWeb && Uri.base.hasAuthority) {
      value = Uri.base.origin;
    }
    return value.replaceAll(RegExp(r'/+$'), '');
  }

  Future<Map<String, dynamic>> get(
    String path, {
    Map<String, Object?> query = const {},
    Map<String, String> headers = const {},
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final root = _baseUrl(prefs);
    if (root.isEmpty) throw StateError('API_BASE_URL is not configured');
    final uri = Uri.parse('$root/channelApi/$path').replace(
      queryParameters: {
        'uniacid': _uniacid(prefs),
        ...query.map((key, value) => MapEntry(key, value?.toString() ?? '')),
      },
    );
    final response = await http.get(uri, headers: _headers(prefs, headers));
    return _unwrap(response);
  }

  Future<Map<String, dynamic>> getPath(
    String path, {
    Map<String, Object?> query = const {},
    Map<String, String> headers = const {},
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final root = _baseUrl(prefs);
    if (root.isEmpty) throw StateError('API_BASE_URL is not configured');
    final uri = Uri.parse('$root/channelApi/$path').replace(
      queryParameters: query.map(
        (key, value) => MapEntry(key, value?.toString() ?? ''),
      ),
    );
    final response = await http.get(uri, headers: _headers(prefs, headers));
    return _unwrap(response);
  }

  Future<Map<String, dynamic>> post(
    String path, {
    Map<String, Object?> data = const {},
    bool jsonBody = false,
    Map<String, String> headers = const {},
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final root = _baseUrl(prefs);
    if (root.isEmpty) throw StateError('API_BASE_URL is not configured');
    final uri = Uri.parse('$root/channelApi/$path');
    final response = await http.post(
      uri,
      headers: {
        ..._headers(prefs, headers),
        'content-type': jsonBody
            ? 'application/json'
            : 'application/x-www-form-urlencoded',
      },
      body: jsonBody
          ? jsonEncode(data)
          : data.map((key, value) => MapEntry(key, value?.toString() ?? '')),
    );
    return _unwrap(response);
  }

  Future<Map<String, dynamic>> put(
    String path, {
    Map<String, Object?> data = const {},
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final root = _baseUrl(prefs);
    if (root.isEmpty) throw StateError('API_BASE_URL is not configured');
    final uri = Uri.parse('$root/channelApi/$path');
    final response = await http.put(
      uri,
      headers: {
        ..._headers(prefs),
        'content-type': 'application/x-www-form-urlencoded',
      },
      body: data.map((key, value) => MapEntry(key, value?.toString() ?? '')),
    );
    return _unwrap(response);
  }

  Future<Map<String, dynamic>> delete(
    String path, {
    Map<String, Object?> data = const {},
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final root = _baseUrl(prefs);
    if (root.isEmpty) throw StateError('API_BASE_URL is not configured');
    final uri = Uri.parse('$root/channelApi/$path').replace(
      queryParameters: data.map((k, v) => MapEntry(k, v?.toString() ?? '')),
    );
    final response = await http.delete(uri, headers: _headers(prefs));
    return _unwrap(response);
  }

  Future<Map<String, dynamic>> sendLoginCode(String mobile) =>
      post('sendSms', data: {'mobile': mobile, 'type': 'register'});

  Future<Map<String, dynamic>> mobileLogin(
    String mobile,
    String code, {
    String partnerId = '',
    String partyAid = '',
  }) => post(
    'mobileLogin',
    data: {
      'mobile': mobile,
      'code': code,
      if (partnerId.isNotEmpty) 'partnerId': partnerId,
      if (partyAid.isNotEmpty) 'partyAid': partyAid,
    },
  );

  Map<String, String> _headers(
    SharedPreferences prefs, [
    Map<String, String> overrides = const {},
  ]) => {
    'appType': apiType,
    'module': module,
    'uniacid': _uniacid(prefs),
    'userId': prefs.getString('userId') ?? '',
    'storeId': prefs.getString('shopId') ?? '',
    'Authorization': 'Bearer ${prefs.getString('token') ?? ''}',
    ...overrides,
  };

  Map<String, dynamic> _unwrap(http.Response response) {
    final decoded = jsonDecode(utf8.decode(response.bodyBytes));
    if (response.statusCode < 200 ||
        response.statusCode >= 300 ||
        decoded is! Map<String, dynamic>) {
      throw Exception('Request failed (${response.statusCode})');
    }
    if (decoded['code'] != 200)
      throw Exception(decoded['msg']?.toString() ?? 'Request failed');
    final data = decoded['data'];
    return data is Map<String, dynamic> ? data : {'value': data};
  }
}
