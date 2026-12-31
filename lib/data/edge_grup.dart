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

class CloudflareHata extends Hata {
  final int durum;
  const CloudflareHata(this.durum, String yazi) : super(yazi);
}

/// Cloudflare canlı grup iletişimi. Supabase kimlik ve üyelik kaynağı olmaya devam eder.
class CloudflareGrup {
  static const apiUrl = String.fromEnvironment('CLOUDFLARE_API_URL');
  bool get hazir => apiUrl.startsWith('https://');

  final Map<String, _GrupBileti> _biletler = {};
  final Map<String, Future<_GrupBileti>> _bekleyenBiletler = {};
  final http.Client _http = http.Client();
  final Map<String, WebSocket> _sockets = {};
  final Map<String, Set<Future<void> Function()>> _akislar = {};

  Uri _uri(String grup, String eylem, [Map<String, String>? query]) {
    final base = apiUrl.replaceFirst(RegExp(r'/+$'), '');
    return Uri.parse('$base/v1/groups/android/$grup/$eylem').replace(queryParameters: query);
  }

  Map<String, dynamic> _json(http.Response response) {
    dynamic data;
    try { data = jsonDecode(utf8.decode(response.bodyBytes)); } catch (_) { data = null; }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      final reason = data is Map ? (data['error'] ?? data['message']) : null;
      throw CloudflareHata(response.statusCode,
          'Cloudflare grup servisi (${response.statusCode}): ${reason ?? 'İstek tamamlanamadı.'}');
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
    // Telefon saati yanlış olsa da süre doğru hesaplansın.
    final sure = data['expires_in'];
    final bitis = sure is num
        ? DateTime.now().millisecondsSinceEpoch ~/ 1000 + sure.toInt()
        : expiry.toInt();
    final value = _GrupBileti(token, bitis, members);
    _biletler[grup] = value;
    return value;
  }

  /// Biletli istek; bilet reddedilirse (401) bir kez yenileyip tekrar dener.
  Future<http.Response> _istek(
    String grup,
    Future<http.Response> Function(Map<String, String> headers) gonder, {
    Duration sure = const Duration(seconds: 12),
  }) async {
    Future<http.Response> dene(_GrupBileti t) => gonder({
          'Authorization': 'Bearer ${t.token}',
          'Content-Type': 'application/json',
        }).timeout(sure);
    final response = await dene(await _bilet(grup));
    if (response.statusCode != 401) return response;
    return dene(await _bilet(grup, yenile: true));
  }

  Future<List<Map<String, dynamic>>> uyeler(String grup) async {
    final data = _json(await _istek(grup, (h) => _http.get(_uri(grup, 'snapshot'), headers: h)));
    final rows = data['members'];
    if (rows is! List) throw const Hata('Cloudflare üye listesi okunamadı.');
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
    _json(await _istek(grup, (h) => _http.post(
      _uri(grup, 'location'), headers: h, body: jsonEncode({'lat': lat, 'lon': lon}),
    )));
  }

  Future<void> konumSil(String grup) async {
    _json(await _istek(grup, (h) => _http.delete(_uri(grup, 'location'), headers: h)));
  }

  /// Canlı snapshot/delta akışı. Bağlantı kesilirse otomatik yeniden bağlanır.
  ///
  /// `async*` kullanılmaz: orada `cancel()` yeni bir mesaj gelene kadar
  /// tamamlanmaz ve mola işlemi yarıda takılır.
  Stream<Map<String, dynamic>> canliAkis(String grup) {
    late final StreamController<Map<String, dynamic>> akis;
    var iptal = false;
    WebSocket? socket;
    Timer? bekleme;
    Completer<void>? uyan;

    void bildir(Map<String, dynamic> olay) {
      if (!iptal) akis.add(olay);
    }

    void birak(WebSocket s) {
      if (identical(_sockets[grup], s)) _sockets.remove(grup);
      unawaited(s.close().then<void>((_) {}, onError: (_) {}));
    }

    Future<void> durdur() async {
      if (iptal) return;
      iptal = true;
      bekleme?.cancel();
      if (uyan?.isCompleted == false) uyan!.complete();
      final s = socket;
      if (s != null) birak(s);
    }

    Future<void> dongu() async {
      var saniye = 2;
      while (!iptal) {
        var baglandi = false;
        try {
          final ticket = await _bilet(grup);
          if (iptal) break;
          final uri = _uri(grup, 'connect').replace(scheme: apiUrl.startsWith('https') ? 'wss' : 'ws');
          final baglanti = WebSocket.connect(uri.toString(), headers: {
            'Authorization': 'Bearer ${ticket.token}',
          });
          final s = await baglanti.timeout(const Duration(seconds: 15), onTimeout: () {
            // Geç açılan bağlantı arkada açık kalmasın.
            unawaited(baglanti.then<void>((w) => w.close(), onError: (_) {}));
            throw TimeoutException('WebSocket');
          });
          socket = s;
          if (iptal) {
            birak(s);
            break;
          }
          baglandi = true;
          _sockets[grup] = s;
          saniye = 2;
          // Native WebSocket ping frames keep the connection alive without
          // generating application-level chat/location messages.
          s.pingInterval = const Duration(seconds: 45);
          bildir({'type': 'status', 'connected': true});
          await for (final raw in s) {
            if (iptal) break;
            try {
              final value = jsonDecode(raw is String ? raw : utf8.decode(raw as List<int>));
              if (value is Map) bildir(Map<String, dynamic>.from(value));
            } catch (_) {}
          }
          // Süre doldu ya da üyelik değişti: yeni bilet al.
          if (s.closeCode == 4001 || s.closeCode == 4003) _biletler.remove(grup);
        } catch (_) {
          if (!baglandi) _biletler.remove(grup);
        } finally {
          final s = socket;
          socket = null;
          if (s != null) birak(s);
        }
        if (iptal) break;
        bildir({'type': 'status', 'connected': false});
        uyan = Completer<void>();
        bekleme = Timer(Duration(seconds: saniye), () => uyan!.complete());
        await uyan!.future;
        if (!baglandi) saniye = (saniye * 2).clamp(2, 30).toInt();
      }
    }

    akis = StreamController<Map<String, dynamic>>(
      onListen: () {
        if (!hazir) {
          unawaited(akis.close());
          return;
        }
        (_akislar[grup] ??= {}).add(durdur);
        unawaited(dongu());
      },
      onCancel: () {
        _akislar[grup]?.remove(durdur);
        return durdur();
      },
    );
    return akis.stream;
  }

  Future<Map<String, dynamic>> mesajGonder(String grup, String text) async =>
      _json(await _istek(grup, (h) => _http.post(
            _uri(grup, 'messages'), headers: h, body: jsonEncode({'text': text}),
          ), sure: const Duration(seconds: 15)));

  Future<List<Map<String, dynamic>>> mesajlariAl(String grup, {int limit = 30, int? before}) async {
    final query = <String, String>{'limit': '${limit.clamp(1, 50)}'};
    if (before != null) query['before'] = '$before';
    final data = _json(await _istek(grup, (h) => _http.get(_uri(grup, 'messages', query), headers: h),
        sure: const Duration(seconds: 15)));
    final rows = data['messages'];
    return rows is List ? rows.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList() : [];
  }

  Future<void> izYukle(String grup, String izId, List<int> bytes, {String contentType = 'application/gpx+xml'}) async {
    _json(await _istek(grup, (h) => _http.put(_uri(grup, 'traces/$izId'),
          headers: {...h, 'Content-Type': contentType}, body: bytes,
        ), sure: const Duration(seconds: 30)));
  }

  Future<void> gruptanAyril(String grup) async {
    // Önce canlı akışı kapat; yoksa yeniden bağlanıp üyeyi geri ekleyebilir.
    for (final durdur in [...?_akislar.remove(grup)]) {
      await durdur();
    }
    _json(await _istek(grup, (h) => _http.post(_uri(grup, 'leave'), headers: h, body: '{}')));
    await biletTemizle(grup);
  }

  Future<List<Map<String, dynamic>>> izleriAl(String grup) async {
    final data = _json(await _istek(grup, (h) => _http.get(_uri(grup, 'traces'), headers: h),
        sure: const Duration(seconds: 15)));
    final rows = data['traces'];
    return rows is List ? rows.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList() : [];
  }

  Future<List<int>> izIndir(String grup, String izId) async {
    final response = await _istek(grup, (h) => _http.get(_uri(grup, 'traces/$izId'), headers: h),
        sure: const Duration(seconds: 30));
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Hata('Sürüş izi indirilemedi (${response.statusCode}).');
    }
    return response.bodyBytes;
  }

  Future<void> biletTemizle(String grup) async { _biletler.remove(grup); _bekleyenBiletler.remove(grup); }
  void dispose() { for (final socket in _sockets.values) { try { socket.close(); } catch (_) {} } _sockets.clear(); _http.close(); _biletler.clear(); _bekleyenBiletler.clear(); }
}

final cloudflareGrup = CloudflareGrup();
