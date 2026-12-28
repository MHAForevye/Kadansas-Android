// Ödeme sağlayıcısının sunucudan sunucuya bildirimi. GENEL ŞABLONDUR: seçilen sağlayıcının
// imza yöntemi ve alan adları farklıdır, aşağıdaki iki bölümü ona göre uyarla.
// Kur: supabase secrets set ODEME_WEBHOOK_SECRET=...
//      supabase functions deploy odeme-bildirimi --no-verify-jwt
const gizli = Deno.env.get('ODEME_WEBHOOK_SECRET') ?? '';

async function imzaDogru(govde: string, imza: string): Promise<boolean> {
  if (gizli.length < 16 || !/^[0-9a-f]{64}$/i.test(imza)) return false;
  const anahtar = await crypto.subtle.importKey(
    'raw', new TextEncoder().encode(gizli), { name: 'HMAC', hash: 'SHA-256' }, false, ['verify']);
  const bayt = new Uint8Array(imza.match(/../g)!.map((h) => parseInt(h, 16)));
  return await crypto.subtle.verify('HMAC', anahtar, bayt, new TextEncoder().encode(govde));
}

Deno.serve(async (istek) => {
  if (istek.method !== 'POST') return new Response('', { status: 405 });
  const govde = await istek.text();
  // 1) Sağlayıcıya göre uyarlanacak: imza doğrulaması
  if (!(await imzaDogru(govde, istek.headers.get('x-imza') ?? ''))) {
    return new Response('imza', { status: 401 });
  }
  // 2) Sağlayıcıya göre uyarlanacak: alan adları
  let v: Record<string, unknown>;
  try { v = JSON.parse(govde); } catch { return new Response('json', { status: 400 }); }
  const url = Deno.env.get('SUPABASE_URL')!;
  const servis = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!;
  const r = await fetch(`${url}/rest/v1/rpc/ds_odeme_bildir`, {
    method: 'POST',
    headers: { apikey: servis, Authorization: `Bearer ${servis}`, 'Content-Type': 'application/json' },
    body: JSON.stringify({
      p_islem: v.islem_id, p_saglayici: 'genel', p_saglayici_islem: v.saglayici_islem_id,
      p_olay: v.olay_id, p_durum: v.durum, p_tutar_kurus: v.tutar_kurus,
    }),
  });
  // Hata durumunda 2xx dönme: sağlayıcı bildirimi yeniden göndersin.
  return new Response(await r.text(), { status: r.ok ? 200 : 500 });
});
