import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../core/config.dart';

/// An error the API (or the network) reported, ready to show to the user.
class ApiException implements Exception {
  final String message;
  final int status;
  final Map<String, List<String>> errors;
  final Map<String, dynamic> body;
  ApiException(this.message, {this.status = 0, this.errors = const {}, this.body = const {}});

  bool get unauthenticated => status == 401;
  @override
  String toString() => message;
}

/// Thin JSON client for the Laravel API (`/api/v1`).
///
/// Sends the bearer token, language and currency on every call and turns
/// error responses (`{message, errors}`) into [ApiException]s.
class ApiClient {
  ApiClient(this._prefs, {String? baseUrl, http.Client? client})
      : baseUrl = (baseUrl ?? AppConfig.apiBaseUrl).replaceAll(RegExp(r'/+$'), ''),
        _http = client ?? http.Client() {
    token = _prefs.getString(_tokenKey);
  }

  static const _tokenKey = 'api_token';
  static const _timeout = Duration(seconds: 30);

  final SharedPreferences _prefs;
  final http.Client _http;
  final String baseUrl;
  String? token;
  String locale = 'en';
  String? currency;

  /// Called when the server rejects the saved token (signed out elsewhere).
  void Function()? onUnauthenticated;

  bool get hasToken => token != null && token!.isNotEmpty;

  void setToken(String? value) {
    token = value;
    if (value == null) {
      _prefs.remove(_tokenKey);
    } else {
      _prefs.setString(_tokenKey, value);
    }
  }

  Map<String, String> get _headers => {
        'Accept': 'application/json',
        'Content-Type': 'application/json',
        'Accept-Language': locale,
        'X-Currency': ?currency,
        if (hasToken) 'Authorization': 'Bearer $token',
      };

  Uri uri(String path, [Map<String, dynamic>? query]) {
    final q = <String, String>{};
    query?.forEach((k, v) {
      if (v == null) return;
      q[k] = v is Iterable ? v.join(',') : '$v';
    });
    return Uri.parse('$baseUrl/${path.replaceAll(RegExp(r'^/+'), '')}').replace(queryParameters: q.isEmpty ? null : q);
  }

  Future<Map<String, dynamic>> get(String path, {Map<String, dynamic>? query}) =>
      _send(() => _http.get(uri(path, query), headers: _headers));

  Future<Map<String, dynamic>> post(String path, [Object? body]) =>
      _send(() => _http.post(uri(path), headers: _headers, body: jsonEncode(body ?? const {})));

  Future<Map<String, dynamic>> put(String path, [Object? body]) =>
      _send(() => _http.put(uri(path), headers: _headers, body: jsonEncode(body ?? const {})));

  Future<Map<String, dynamic>> delete(String path) => _send(() => _http.delete(uri(path), headers: _headers));

  /// A form with pictures (multipart). [files]: the pictures of each field.
  Future<Map<String, dynamic>> upload(String path, Map<String, String> fields, {Map<String, List<Uint8List>> files = const {}}) =>
      _send(() async {
        final req = http.MultipartRequest('POST', uri(path))
          ..headers.addAll({..._headers}..remove('Content-Type'))
          ..fields.addAll(fields);
        files.forEach((field, pictures) {
          for (final (i, bytes) in pictures.indexed) {
            req.files.add(http.MultipartFile.fromBytes(field, bytes, filename: 'photo_${i + 1}.jpg'));
          }
        });
        return http.Response.fromStream(await _http.send(req));
      }, timeout: const Duration(seconds: 90));

  /// A file the server sends as it is (the invoice PDF).
  Future<Uint8List> bytes(String path) async {
    http.Response res;
    try {
      res = await _http.get(uri(path), headers: {..._headers, 'Accept': 'application/pdf, application/json'}).timeout(const Duration(seconds: 60));
    } on TimeoutException {
      throw ApiException('The server took too long to answer. Please try again.');
    } catch (_) {
      throw ApiException('Can\'t reach the store. Check your internet connection.');
    }
    if (res.statusCode >= 200 && res.statusCode < 300) return res.bodyBytes;
    throw ApiException(res.statusCode == 401 ? 'Please sign in again.' : 'Could not download the file (${res.statusCode}).', status: res.statusCode);
  }

  /// Every page of a paginated list (`{data, meta: {last_page}}`).
  Future<List<dynamic>> all(String path, {Map<String, dynamic>? query, int perPage = 100, int maxPages = 20}) async {
    final out = <dynamic>[];
    for (var page = 1; page <= maxPages; page++) {
      final res = await get(path, query: {...?query, 'per_page': perPage, 'page': page});
      final data = res['data'];
      if (data is List) out.addAll(data);
      final meta = res['meta'];
      final last = meta is Map ? (meta['last_page'] as num?)?.toInt() ?? 1 : 1;
      if (page >= last) break;
    }
    return out;
  }

  Future<Map<String, dynamic>> _send(Future<http.Response> Function() request, {Duration timeout = _timeout}) async {
    http.Response res;
    try {
      res = await request().timeout(timeout);
    } on TimeoutException {
      throw ApiException('The server took too long to answer. Please try again.');
    } catch (_) {
      // SocketException / ClientException: no connection or server down
      throw ApiException('Can\'t reach the store. Check your internet connection.');
    }

    Map<String, dynamic> body = const {};
    final text = _localMedia(utf8.decode(res.bodyBytes, allowMalformed: true));
    if (text.trim().isNotEmpty) {
      try {
        final decoded = jsonDecode(text);
        body = decoded is Map<String, dynamic> ? decoded : {'data': decoded};
      } on FormatException {
        body = const {};
      }
    }

    if (res.statusCode >= 200 && res.statusCode < 300) return body;

    if (res.statusCode == 401 && hasToken) {
      setToken(null);
      onUnauthenticated?.call();
    }

    final errors = <String, List<String>>{};
    final raw = body['errors'];
    if (raw is Map) {
      raw.forEach((k, v) => errors['$k'] = v is List ? v.map((e) => '$e').toList() : ['$v']);
    }
    var message = body['message'] is String ? body['message'] as String : '';
    // a validation error: show the first field message, it is the specific one
    if (errors.isNotEmpty && (message.isEmpty || res.statusCode == 422)) message = errors.values.first.first;
    if (message.isEmpty) {
      message = switch (res.statusCode) {
        401 => 'Please sign in again.',
        403 => 'You are not allowed to do that.',
        404 => 'Not found.',
        429 => 'Too many attempts. Please wait a minute and try again.',
        >= 500 => 'Something went wrong on our side. Please try again.',
        _ => 'Request failed (${res.statusCode}).',
      };
    }
    throw ApiException(message, status: res.statusCode, errors: errors, body: body);
  }

  /// Media URLs point at the host Laravel thinks it runs on (often
  /// 127.0.0.1). On a phone/emulator that is the device itself, so serve them
  /// from the host the app actually talks to.
  late final String _origin = () {
    final u = Uri.parse(baseUrl);
    return '${u.scheme}://${u.host}${u.hasPort ? ':${u.port}' : ''}';
  }();

  /// A page of the website itself (not the API).
  Uri page(String path, [Map<String, String>? query]) => Uri.parse('$_origin/$path').replace(queryParameters: query);

  /// A signed link (signed on its path only) moved to the host and scheme
  /// the app talks to: the server behind a proxy may write http:// or
  /// another host name, which Android would block or not reach.
  String onServer(String url) {
    final u = Uri.tryParse(url);
    if (u == null || u.path.isEmpty) return url;
    return '$_origin${u.path}${u.hasQuery ? '?${u.query}' : ''}';
  }

  String _localMedia(String text) {
    final host = Uri.parse(baseUrl).host;
    if (host == '127.0.0.1' || host == 'localhost') return text;
    final escaped = _origin.replaceAll('/', r'\/');
    return text.replaceAllMapped(
      RegExp(r'https?:\\?/\\?/(?:127\.0\.0\.1|localhost)(?::\d+)?'),
      (m) => m[0]!.contains(r'\/') ? escaped : _origin,
    );
  }
}
