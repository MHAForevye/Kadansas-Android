import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../core/tema.dart';
import 'sunucu.dart';

class _GrupBileti {
  final String token;
  final int expiresAt;
  final List<Map<String, dynamic>> members;
  const _GrupBileti(this.token, this.expiresAt, this.members);
}

/// Cloudflare canlı grup iletişimi. Supabase kimlik ve üyelik kaynağı olmaya devam eder.
class CloudflareGrup {
  static const apiUrl = String.fromEnvironment('CLOUDFLARE_API_URL');
  bool get hazir => apiUrl.startsWith('https://');

  final Map<String, _GrupBileti> _biletler = {};
  final Map<String, Future<_GrupBileti>> _bekleyenBiletler = {};
  final http.Client _http = http.Client();
  final Map<String, WebSocket> _sockets = {};

  Uri _uri(String grup, String eylem, [Map<String, String>? query]) {
    final base = apiUrl.replaceFirst(RegExp(r'/+$'), '');
    return Uri.parse('$base/v1/groups/android/$grup/$eylem').replace(queryParameters: query);
  }

  Map<String, dynamic> _json(http.Response response) {
    dynamic data;
    try { data = jsonDecode(utf8.decode(response.bodyBytes)); } catch (_) { data = null; }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      final reason = data is Map ? (data['error'] ?? data['message']) : null;
      throw Hata('Cloudflare grup servisi (${response.statusCode}): ${reason ?? 'İstek tamamlanamadı.'}');
    }
    if (data is! Map<String, dynamic>) throw const Hata('Cloudflare geçersiz yanıt döndürdü.');
    return data;
  }

  Future<_GrupBileti> _bilet(String grup, {bool yenile = false}) async {
    final cached = _biletler[grup];
    final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    if (!yenile && cached != null && cached.expiresAt > now + 45) return cached;
    final pending = _bekleyenBiletler[grup];
    if (!yenile && pending != null) return pending;
    final future = _yeniBilet(grup);
    _bekleyenBiletler[grup] = future;
    try { return await future; }
    finally { if (identical(_bekleyenBiletler[grup], future)) _bekleyenBiletler.remove(grup); }
  }

  Future<_GrupBileti> _yeniBilet(String grup) async {
    final accessToken = await sunucu.erisimBelirteci();
    final response = await _http.post(
      _uri(grup, 'ticket'),
      headers: {'Authorization': 'Bearer $accessToken', 'Content-Type': 'application/json'},
      body: '{}',
    ).timeout(const Duration(seconds: 15));
    final data = _json(response);
    final token = data['ticket'];
    final expiry = data['expires_at'];
    final rows = data['members'];
    if (token is! String || expiry is! num) throw const Hata('Cloudflare grup bileti alınamadı.');
    final members = rows is List
        ? rows.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList()
        : <Map<String, dynamic>>[];
    final value = _GrupBileti(token, expiry.toInt(), members);
    _biletler[grup] = value;
    return value;
  }

  Future<Map<String, String>> _headers(String grup) async => {
    'Authorization': 'Bearer ${(await _bilet(grup)).token}',
    'Content-Type': 'application/json',
  };

  Future<List<Map<String, dynamic>>> uyeler(String grup) async {
    final ticket = await _bilet(grup);
    final response = await _http.get(_uri(grup, 'snapshot'), headers: {
      'Authorization': 'Bearer ${ticket.token}',
    }).timeout(const Duration(seconds: 12));
    final data = _json(response);
    final rows = data['members'];
    if (rows is! List) return ticket.members;
    return rows.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
  }

  Future<void> konumGonder(String grup, double lat, double lon) async {
    final socket = _sockets[grup];
    if (socket != null && socket.readyState == WebSocket.open) {
      try {
        socket.add(jsonEncode({'type': 'location', 'lat': lat, 'lon': lon}));
        return;
      } catch (_) {
        // If the existing socket is closing, fall back to the HTTPS endpoint.
      }
    }
    Future<http.Response> send(_GrupBileti t) => _http.post(
      _uri(grup, 'location'),
      headers: {'Authorization': 'Bearer ${t.token}', 'Content-Type': 'application/json'},
      body: jsonEncode({'lat': lat, 'lon': lon}),
    ).timeout(const Duration(seconds: 12));
    var ticket = await _bilet(grup);
    var response = await send(ticket);
    if (response.statusCode == 401) {
      ticket = await _bilet(grup, yenile: true);
      response = await send(ticket);
    }
    _json(response);
  }

  Future<void> konumSil(String grup) async {
    final response = await _http.delete(_uri(grup, 'location'), headers: await _headers(grup))
        .timeout(const Duration(seconds: 12));
    _json(response);
  }

  /// Canlı snapshot/delta akışı. Bağlantı kesilirse otomatik yeniden bağlanır.
  Stream<Map<String, dynamic>> canliAkis(String grup) async* {
    if (!hazir) return;
    var backoffSeconds = 2;
    while (true) {
      WebSocket? socket;
      var connected = false;
      try {
        final ticket = await _bilet(grup);
        final uri = _uri(grup, 'connect').replace(scheme: 'wss');
        socket = await WebSocket.connect(uri.toString(), headers: {
          'Authorization': 'Bearer ${ticket.token}',
        }).timeout(const Duration(seconds: 15));
        connected = true;
        _sockets[grup] = socket;
        backoffSeconds = 2;
        // Native WebSocket ping frames keep the connection alive without
        // generating application-level chat/location messages.
        socket.pingInterval = const Duration(seconds: 45);
        yield {'type': 'status', 'connected': true};
        await for (final raw in socket) {
          try {
            final value = jsonDecode(raw is String ? raw : utf8.decode(raw as List<int>));
            if (value is Map) yield Map<String, dynamic>.from(value);
          } catch (_) {}
        }
      } catch (_) {
        yield {'type': 'status', 'connected': false};
      } finally {
        if (socket != null && identical(_sockets[grup], socket)) _sockets.remove(grup);
        try { await socket?.close(); } catch (_) {}
      }
      await Future<void>.delayed(Duration(seconds: backoffSeconds));
      if (!connected) backoffSeconds = (backoffSeconds * 2).clamp(2, 30).toInt();
    }
  }

  Future<Map<String, dynamic>> mesajGonder(String grup, String text) async {
    final response = await _http.post(_uri(grup, 'messages'),
      headers: await _headers(grup), body: jsonEncode({'text': text}),
    ).timeout(const Duration(seconds: 15));
    return _json(response);
  }

  Future<List<Map<String, dynamic>>> mesajlariAl(String grup, {int limit = 30, int? before}) async {
    final query = <String, String>{'limit': '${limit.clamp(1, 50)}'};
    if (before != null) query['before'] = '$before';
    final response = await _http.get(_uri(grup, 'messages', query), headers: await _headers(grup))
        .timeout(const Duration(seconds: 15));
    final data = _json(response);
    final rows = data['messages'];
    return rows is List ? rows.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList() : [];
  }

  Future<void> izYukle(String grup, String izId, List<int> bytes, {String contentType = 'application/gpx+xml'}) async {
    final response = await _http.put(_uri(grup, 'traces/$izId'),
      headers: {'Authorization': 'Bearer ${(await _bilet(grup)).token}', 'Content-Type': contentType},
      body: bytes,
    ).timeout(const Duration(seconds: 30));
    _json(response);
  }

  Future<void> gruptanAyril(String grup) async {
    final response = await _http.post(_uri(grup, 'leave'), headers: await _headers(grup), body: '{}')
        .timeout(const Duration(seconds: 12));
    _json(response);
    _biletler.remove(grup);
    _bekleyenBiletler.remove(grup);
  }

  Future<List<Map<String, dynamic>>> izleriAl(String grup) async {
    final response = await _http.get(_uri(grup, 'traces'), headers: await _headers(grup))
        .timeout(const Duration(seconds: 15));
    final data = _json(response);
    final rows = data['traces'];
    return rows is List ? rows.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList() : [];
  }

  Future<List<int>> izIndir(String grup, String izId) async {
    final response = await _http.get(_uri(grup, 'traces/$izId'), headers: await _headers(grup))
        .timeout(const Duration(seconds: 30));
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Hata('Sürüş izi indirilemedi (${response.statusCode}).');
    }
    return response.bodyBytes;
  }

  Future<void> biletTemizle(String grup) async { _biletler.remove(grup); _bekleyenBiletler.remove(grup); }
  void dispose() { for (final socket in _sockets.values) { try { socket.close(); } catch (_) {} } _sockets.clear(); _http.close(); _biletler.clear(); _bekleyenBiletler.clear(); }
}

final cloudflareGrup = CloudflareGrup();
