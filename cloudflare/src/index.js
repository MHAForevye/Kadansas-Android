// Kadansas canlı grup servisi. Kimlik ve üyelik kaynağı Supabase'dir.
// Uygulama tarafı: lib/data/edge_grup.dart
import { DurableObject } from 'cloudflare:workers';

const BILET_SN = 600; // üyelik en geç 10 dakikada bir Supabase'den yeniden doğrulanır
const KONUM_SN = 3600; // Supabase'deki 1 saatlik konum ömrüyle aynı
const SAKLAMA_SN = 7 * 24 * 3600; // D1'deki mesaj ve izler
const IZ_SINIRI = 1_500_000; // D1 satır sınırı 2 MB

const YOL = /^\/v1\/groups\/android\/([0-9a-fA-F-]{36})\/(ticket|snapshot|location|connect|messages|leave|traces)(?:\/([A-Za-z0-9_-]{1,80}))?$/;

const simdi = () => Math.floor(Date.now() / 1000);
const json = (veri, status = 200) => Response.json(veri, { status });
const hata = (status, error) => json({ error }, status);
const bearer = (istek) => /^Bearer (.+)$/.exec(istek.headers.get('Authorization') || '')?.[1];

export default {
  async fetch(istek, env) {
    const url = new URL(istek.url);
    if (url.pathname === '/' || url.pathname === '/health') {
      return json({ ok: true, supabase: !!(env.SUPABASE_URL && env.SUPABASE_ANON_KEY), d1: !!env.DB });
    }
    const m = YOL.exec(url.pathname);
    if (!m) return hata(404, 'Bilinmeyen adres.');
    const [, ham, eylem, izId] = m;
    const grupId = ham.toLowerCase();
    const grup = env.GRUPLAR.get(env.GRUPLAR.idFromName(grupId));
    const token = bearer(istek);
    if (!token) return hata(401, 'Yetki gerekli.');

    try {
      if (eylem === 'ticket') {
        if (istek.method !== 'POST') return hata(405, 'Yöntem desteklenmiyor.');
        return await biletIste(env, grup, grupId, token);
      }
      // WebSocket yükseltmesi doğrudan Durable Object'e gider.
      if (eylem === 'connect') return await grup.fetch(istek);

      const kim = await grup.biletKim(token);
      if (!kim) return hata(401, 'Bilet geçersiz veya süresi dolmuş.');

      if (eylem === 'snapshot' && istek.method === 'GET') return json({ members: await grup.anlik() });
      if (eylem === 'leave' && istek.method === 'POST') {
        await grup.ayril(kim.id);
        return json({ ok: true });
      }
      if (eylem === 'location') {
        if (istek.method === 'DELETE') {
          await grup.konumSil(kim.id);
          return json({ ok: true });
        }
        if (istek.method === 'POST') {
          const g = await istek.json().catch(() => null);
          if (!(await grup.konumYaz(kim.id, g?.lat, g?.lon))) return hata(400, 'Konum geçersiz.');
          return json({ ok: true });
        }
      }
      if (eylem === 'messages' || eylem === 'traces') {
        if (!env.DB) return hata(503, 'D1 veritabanı bağlı değil.');
        await semaKur(env.DB);
        return eylem === 'messages'
          ? await mesajlar(istek, url, env.DB, grup, grupId, kim)
          : await izler(istek, env.DB, grupId, kim, izId);
      }
      return hata(405, 'Yöntem desteklenmiyor.');
    } catch (e) {
      console.error(e);
      return hata(500, 'Sunucu hatası.');
    }
  },
};

// Kullanıcının kendi belirteciyle grup_uyeleri çağrılır: RLS/üyelik denetimi
// Supabase'de kalır, service_role anahtarı gerekmez.
async function biletIste(env, grup, grupId, token) {
  if (!env.SUPABASE_URL || !env.SUPABASE_ANON_KEY) return hata(503, 'Worker Supabase ayarları eksik.');
  const r = await fetch(`${env.SUPABASE_URL.replace(/\/+$/, '')}/rest/v1/rpc/grup_uyeleri`, {
    method: 'POST',
    headers: {
      apikey: env.SUPABASE_ANON_KEY,
      Authorization: `Bearer ${token}`,
      'Content-Type': 'application/json',
    },
    body: JSON.stringify({ p_id: grupId }),
  });
  if (r.status === 401 || r.status === 403) return hata(401, 'Supabase oturumu reddedildi.');
  if (!r.ok) return hata(503, `Supabase üyelik denetimi başarısız (${r.status}).`);
  const satirlar = await r.json();
  // İmzayı az önce Supabase doğruladı; burada yalnızca kullanıcı kimliği okunur.
  let uid;
  try {
    uid = JSON.parse(atob(token.split('.')[1].replace(/-/g, '+').replace(/_/g, '/'))).sub;
  } catch {
    return hata(401, 'Belirteç okunamadı.');
  }
  if (!Array.isArray(satirlar) || !satirlar.some((s) => s.user_id === uid)) {
    return hata(403, 'Grup sona ermiş veya üyesi değilsin.');
  }
  return json(await grup.biletVer(uid, satirlar.map((s) => ({ user_id: s.user_id, ad: s.ad || 'Sürücü' }))));
}

export class Grup extends DurableObject {
  constructor(ctx, env) {
    super(ctx, env);
    this.sql = ctx.storage.sql;
    this.tablolar();
  }

  tablolar() {
    this.sql.exec(`CREATE TABLE IF NOT EXISTS uye (user_id TEXT PRIMARY KEY, ad TEXT);
      CREATE TABLE IF NOT EXISTS konum (user_id TEXT PRIMARY KEY, lat REAL, lon REAL, zaman INTEGER);
      CREATE TABLE IF NOT EXISTS bilet (token TEXT PRIMARY KEY, user_id TEXT, bitis INTEGER);`);
  }

  satirlar(sorgu, ...degerler) {
    return this.sql.exec(sorgu, ...degerler).toArray();
  }

  async biletVer(uid, uyeler) {
    const imza = (l) => JSON.stringify(l.map((u) => [u.user_id, u.ad]).sort());
    const degisti = imza(uyeler) !== imza(this.satirlar('SELECT user_id, ad FROM uye'));
    if (degisti) {
      this.sql.exec('DELETE FROM uye');
      for (const u of uyeler) this.sql.exec('INSERT OR REPLACE INTO uye VALUES (?, ?)', u.user_id, u.ad);
      this.sql.exec('DELETE FROM konum WHERE user_id NOT IN (SELECT user_id FROM uye)');
      this.sql.exec('DELETE FROM bilet WHERE user_id NOT IN (SELECT user_id FROM uye)');
      const kalan = new Set(uyeler.map((u) => u.user_id));
      for (const ws of this.ctx.getWebSockets()) {
        if (!kalan.has(ws.deserializeAttachment()?.uid)) kapat(ws, 4003, 'uye degil');
      }
    }
    this.sql.exec('DELETE FROM bilet WHERE bitis <= ?', simdi());
    const ticket = `${crypto.randomUUID()}${crypto.randomUUID()}`;
    const bitis = simdi() + BILET_SN;
    this.sql.exec('INSERT INTO bilet VALUES (?, ?, ?)', ticket, uid, bitis);
    if ((await this.ctx.storage.getAlarm()) === null) {
      await this.ctx.storage.setAlarm(Date.now() + KONUM_SN * 1000);
    }
    const members = this.anlik();
    if (degisti) this.yayinla({ type: 'snapshot', members });
    return { ticket, expires_at: bitis, expires_in: BILET_SN, members };
  }

  biletKim(token) {
    const s = this.satirlar('SELECT user_id, bitis FROM bilet WHERE token = ? AND bitis > ?', token, simdi())[0];
    if (!s) return null;
    const u = this.satirlar('SELECT ad FROM uye WHERE user_id = ?', s.user_id)[0];
    return { id: s.user_id, ad: u?.ad || 'Sürücü', bitis: s.bitis };
  }

  anlik() {
    const an = simdi();
    return this.satirlar(
      'SELECT u.user_id, u.ad, k.lat, k.lon, k.zaman FROM uye u LEFT JOIN konum k ON k.user_id = u.user_id'
    ).map(({ user_id, ad, lat, lon, zaman }) => {
      const taze = zaman != null && an - zaman < KONUM_SN;
      return { user_id, ad, lat: taze ? lat : null, lon: taze ? lon : null, yas: taze ? an - zaman : 0 };
    });
  }

  konumYaz(uid, lat, lon) {
    if (typeof lat !== 'number' || typeof lon !== 'number' || !(Math.abs(lat) <= 90) || !(Math.abs(lon) <= 180)) {
      return false;
    }
    const an = simdi();
    this.sql.exec('INSERT OR REPLACE INTO konum VALUES (?, ?, ?, ?)', uid, lat, lon, an);
    this.yayinla({ type: 'locations', locations: [{ user_id: uid, lat, lon, updated_at: an, yas: 0 }] });
    return true;
  }

  konumSil(uid) {
    this.sql.exec('DELETE FROM konum WHERE user_id = ?', uid);
    this.yayinla({ type: 'location_removed', user_id: uid });
  }

  ayril(uid) {
    this.sql.exec('DELETE FROM konum WHERE user_id = ?', uid);
    this.sql.exec('DELETE FROM bilet WHERE user_id = ?', uid);
    this.sql.exec('DELETE FROM uye WHERE user_id = ?', uid);
    for (const ws of this.ctx.getWebSockets(uid)) kapat(ws, 1000, 'gruptan ayrildi');
    this.yayinla({ type: 'snapshot', members: this.anlik() });
  }

  // Süresi dolan soket veri alamaz; uygulama yeni biletle yeniden bağlanır.
  yayinla(olay) {
    const metin = JSON.stringify(olay);
    const an = simdi();
    for (const ws of this.ctx.getWebSockets()) {
      if ((ws.deserializeAttachment()?.bitis ?? 0) <= an) {
        kapat(ws, 4001, 'bilet suresi doldu');
        continue;
      }
      try {
        ws.send(metin);
      } catch {}
    }
  }

  async fetch(istek) {
    if (istek.headers.get('Upgrade')?.toLowerCase() !== 'websocket') return hata(426, 'WebSocket gerekli.');
    const kim = this.biletKim(bearer(istek));
    if (!kim) return hata(401, 'Bilet geçersiz veya süresi dolmuş.');
    const [istemci, sunucu] = Object.values(new WebSocketPair());
    this.ctx.acceptWebSocket(sunucu, [kim.id]); // uykuya alınabilen (hibernation) soket
    sunucu.serializeAttachment({ uid: kim.id, bitis: kim.bitis });
    sunucu.send(JSON.stringify({ type: 'snapshot', members: this.anlik() }));
    return new Response(null, { status: 101, webSocket: istemci });
  }

  webSocketMessage(ws, ham) {
    const ek = ws.deserializeAttachment();
    const an = simdi();
    if (!ek || an > ek.bitis + 30) return kapat(ws, 4001, 'bilet suresi doldu');
    let m;
    try {
      m = JSON.parse(ham);
    } catch {
      return;
    }
    if (m?.type === 'location') this.konumYaz(ek.uid, m.lat, m.lon);
    if (an >= ek.bitis) kapat(ws, 4001, 'bilet suresi doldu');
  }

  webSocketClose(ws) {
    kapat(ws, 1000, 'kapandi');
  }

  async alarm() {
    const an = simdi();
    this.sql.exec('DELETE FROM konum WHERE zaman <= ?', an - KONUM_SN);
    this.sql.exec('DELETE FROM bilet WHERE bitis <= ?', an);
    const kalan = this.satirlar('SELECT (SELECT COUNT(*) FROM konum) + (SELECT COUNT(*) FROM bilet) AS n')[0].n;
    if (kalan > 0 || this.ctx.getWebSockets().length > 0) {
      await this.ctx.storage.setAlarm(Date.now() + KONUM_SN * 1000);
    } else {
      await this.ctx.storage.deleteAll();
      this.tablolar();
    }
  }
}

function kapat(ws, kod, neden) {
  try {
    ws.close(kod, neden);
  } catch {}
}

// ---------------------------------------------------------------- D1

let sema;
function semaKur(db) {
  sema ??= db
    .batch([
      db.prepare(`CREATE TABLE IF NOT EXISTS kd_mesaj (id INTEGER PRIMARY KEY AUTOINCREMENT,
        grup TEXT NOT NULL, user_id TEXT NOT NULL, ad TEXT, metin TEXT NOT NULL, zaman INTEGER NOT NULL)`),
      db.prepare('CREATE INDEX IF NOT EXISTS kd_mesaj_grup ON kd_mesaj (grup, id)'),
      db.prepare(`CREATE TABLE IF NOT EXISTS kd_iz (grup TEXT NOT NULL, iz_id TEXT NOT NULL,
        user_id TEXT NOT NULL, ad TEXT, tur TEXT, boyut INTEGER, veri BLOB NOT NULL, zaman INTEGER NOT NULL,
        PRIMARY KEY (grup, iz_id))`),
    ])
    .catch((e) => {
      sema = undefined;
      throw e;
    });
  return sema;
}

async function mesajlar(istek, url, db, grup, grupId, kim) {
  if (istek.method === 'POST') {
    const govde = await istek.json().catch(() => null);
    const text = typeof govde?.text === 'string' ? govde.text.trim() : '';
    if (!text || text.length > 500) return hata(400, 'Mesaj 1-500 karakter olmalı.');
    const an = simdi();
    await db.prepare('DELETE FROM kd_mesaj WHERE zaman < ?').bind(an - SAKLAMA_SN).run();
    const s = await db
      .prepare('INSERT INTO kd_mesaj (grup, user_id, ad, metin, zaman) VALUES (?, ?, ?, ?, ?) RETURNING id')
      .bind(grupId, kim.id, kim.ad, text, an)
      .first();
    const mesaj = { id: s.id, user_id: kim.id, ad: kim.ad, text, created_at: an };
    await grup.yayinla({ type: 'message', ...mesaj });
    return json(mesaj);
  }
  if (istek.method !== 'GET') return hata(405, 'Yöntem desteklenmiyor.');
  const limit = Math.min(Math.max(parseInt(url.searchParams.get('limit'), 10) || 30, 1), 50);
  const once = parseInt(url.searchParams.get('before'), 10) || Number.MAX_SAFE_INTEGER;
  const { results } = await db
    .prepare(`SELECT id, user_id, ad, metin AS text, zaman AS created_at FROM kd_mesaj
      WHERE grup = ? AND id < ? AND zaman >= ? ORDER BY id DESC LIMIT ?`)
    .bind(grupId, once, simdi() - SAKLAMA_SN, limit)
    .all();
  return json({ messages: results.reverse() });
}

async function izler(istek, db, grupId, kim, izId) {
  const sinir = simdi() - SAKLAMA_SN;
  if (istek.method === 'PUT' && izId) {
    if (Number(istek.headers.get('Content-Length')) > IZ_SINIRI) return hata(413, 'İz dosyası çok büyük.');
    const veri = await istek.arrayBuffer();
    if (!veri.byteLength) return hata(400, 'İz dosyası boş.');
    if (veri.byteLength > IZ_SINIRI) return hata(413, 'İz dosyası çok büyük.');
    await db.prepare('DELETE FROM kd_iz WHERE zaman < ?').bind(sinir).run();
    const s = await db
      .prepare(`INSERT INTO kd_iz VALUES (?, ?, ?, ?, ?, ?, ?, ?)
        ON CONFLICT (grup, iz_id) DO UPDATE SET veri = excluded.veri, tur = excluded.tur,
          boyut = excluded.boyut, zaman = excluded.zaman WHERE kd_iz.user_id = excluded.user_id`)
      .bind(grupId, izId, kim.id, kim.ad, istek.headers.get('Content-Type') || 'application/gpx+xml',
        veri.byteLength, veri, simdi())
      .run();
    if (!s.meta.changes) return hata(403, 'Bu iz başka bir üyeye ait.');
    return json({ ok: true, id: izId });
  }
  if (istek.method !== 'GET') return hata(405, 'Yöntem desteklenmiyor.');
  if (izId) {
    const s = await db.prepare('SELECT tur, veri FROM kd_iz WHERE grup = ? AND iz_id = ? AND zaman >= ?')
      .bind(grupId, izId, sinir).first();
    if (!s) return hata(404, 'İz bulunamadı.');
    return new Response(new Uint8Array(s.veri), { headers: { 'Content-Type': s.tur } });
  }
  const { results } = await db
    .prepare(`SELECT iz_id AS id, user_id, ad, boyut AS size, tur AS content_type, zaman AS created_at
      FROM kd_iz WHERE grup = ? AND zaman >= ? ORDER BY zaman DESC LIMIT 100`)
    .bind(grupId, sinir)
    .all();
  return json({ traces: results });
}
