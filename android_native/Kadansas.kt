package __PKG__

import android.app.*
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.*
import android.os.Build
import android.os.Bundle
import android.os.SystemClock
import android.view.View
import android.widget.RemoteViews
import org.json.JSONArray
import org.json.JSONObject
import java.io.File
import java.text.SimpleDateFormat
import java.util.*

object Yerel {
    private val widgetlar = listOf(HizliWidget::class.java, CanliWidget::class.java, IstatistikWidget::class.java, HedefWidget::class.java)
    fun oku(c: Context, k: String): String? = c.getSharedPreferences("FlutterSharedPreferences", 0).getString("flutter.$k", null)
    fun bicim(f: String, t: Long): String = SimpleDateFormat(f, Locale.US).format(Date(t))
    fun zaman(s: String): Long = try { SimpleDateFormat("yyyy-MM-dd'T'HH:mm:ss", Locale.US).parse(s.take(19))!!.time } catch (_: Exception) { 0L }
    fun dosya(c: Context) = File(c.getDir("flutter", 0), "aktif_surus.json")
    fun aktif(c: Context): JSONObject? = try {
        JSONObject(dosya(c).readText()).takeIf { System.currentTimeMillis() - zaman(it.optString("baslangic")) < 86_400_000L }
    } catch (_: Exception) { null }
    fun gecmis(c: Context): List<JSONObject> = try {
        val a = JSONArray(oku(c, "surus_gecmisi") ?: "[]"); (0 until a.length()).map { a.getJSONObject(it) }
    } catch (_: Exception) { emptyList() }
    fun haftaBasi(): String {
        val t = Calendar.getInstance()
        t.add(Calendar.DAY_OF_MONTH, -((t.get(Calendar.DAY_OF_WEEK) + 5) % 7))
        return bicim("yyyy-MM-dd", t.timeInMillis)
    }
    /** km, saniye, adet */
    fun toplam(c: Context, ilkGun: String): Triple<Double, Long, Int> {
        val l = gecmis(c).filter { it.optString("baslangic").take(10) >= ilkGun }
        return Triple(l.sumOf { it.optDouble("mesafe", 0.0) } / 1000, l.sumOf { it.optLong("sure_s") }, l.size)
    }
    fun sure(s: Long) = "${s / 3600} sa ${s % 3600 / 60} dk"

    fun ac(c: Context, hedef: String): PendingIntent = PendingIntent.getActivity(c, hedef.hashCode(),
        Intent(c, MainActivity::class.java).putExtra("ac", hedef)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP),
        PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)

    fun bildir(c: Context, id: Int, baslik: String, metin: String, hedef: String) {
        val nm = c.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        val kanal = "kadansas_$id"
        val b = if (Build.VERSION.SDK_INT >= 26) {
            val ad = listOf("Sürüş", "Hatırlatıcı", "Hedef")[id - 1]
            nm.createNotificationChannel(NotificationChannel(kanal, ad, NotificationManager.IMPORTANCE_DEFAULT))
            Notification.Builder(c, kanal)
        } else @Suppress("DEPRECATION") Notification.Builder(c)
        nm.notify(id, b.setSmallIcon(android.R.drawable.ic_menu_mylocation).setContentTitle(baslik).setContentText(metin)
            .setContentIntent(ac(c, hedef)).setVisibility(Notification.VISIBILITY_PRIVATE).setAutoCancel(true).build())
    }

    /** Android 8+: widget'ı ana ekrana ekleme penceresini açar. */
    fun sabitle(c: Context, i: Int): Boolean {
        if (Build.VERSION.SDK_INT < 26) return false
        val m = AppWidgetManager.getInstance(c)
        return m.isRequestPinAppWidgetSupported &&
            m.requestPinAppWidget(ComponentName(c, widgetlar[i]), null, null)
    }

    fun yenile(c: Context) {
        val m = AppWidgetManager.getInstance(c)
        widgetlar.forEachIndexed { tur, k -> m.getAppWidgetIds(ComponentName(c, k)).forEach { ciz(c, m, it, tur) } }
        olaylar(c)
    }

    private fun olaylar(c: Context) {
        val p = c.getSharedPreferences("kadansas_yerel", 0)
        val son = gecmis(c).maxOfOrNull { it.optString("baslangic") } ?: ""
        val onceki = p.getString("son", null)
        if (onceki != null && son > onceki && son.take(10) == bicim("yyyy-MM-dd", System.currentTimeMillis()) && oku(c, "bild_surus") != "0")
            bildir(c, 1, "Sürüşün kaydedildi", "Sürüş özetin hazır.", "istatistik")
        p.edit().putString("son", son).apply()
        val h = oku(c, "hedef_km")?.toDoubleOrNull() ?: return
        if (h <= 0 || oku(c, "bild_hedef") == "0") return
        val km = toplam(c, haftaBasi()).first
        val seviye = if (km >= h) 100 else if (km >= h / 2) 50 else return
        val anahtar = "${haftaBasi()}:$seviye"
        if (p.getBoolean(anahtar, false)) return
        bildir(c, 3, "Haftalık hedef", if (seviye == 100) "Tebrikler! Hedefini tamamladın." else "Hedefinin yarısını tamamladın!", "hedef")
        p.edit().putBoolean(anahtar, true).apply()
    }

    fun ciz(c: Context, m: AppWidgetManager, id: Int, tur: Int) {
        val v = RemoteViews(c.packageName, R.layout.kadansas_widget)
        val genis = m.getAppWidgetOptions(id).getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH) >= 220
        fun yaz(i: Int, s: String) { v.setTextViewText(i, s); v.setViewVisibility(i, if (s.isEmpty()) View.GONE else View.VISIBLE) }
        listOf(R.id.zaman, R.id.bar, R.id.buton).forEach { v.setViewVisibility(it, View.GONE) }
        fun buton(s: String) = yaz(R.id.buton, s)
        val a = aktif(c)
        val sonSurus = gecmis(c).maxByOrNull { it.optString("baslangic") }?.let { "Son: %.1f km · %s".format(it.optDouble("mesafe", 0.0) / 1000, sure(it.optLong("sure_s"))) } ?: "İlk sürüşünü kaydet"
        var baslik = ""; var buyuk = ""; var ayrinti = ""; var hedef = "ana"
        when (tur) {
            0 -> {
                baslik = if (a == null) "Sürüşe hazır mısın?" else "Sürüş devam ediyor"
                ayrinti = sonSurus; hedef = "sur"; buton(if (a == null) "Sürüşü Başlat" else "Sürüşe dön")
            }
            1 -> if (a == null) { baslik = "Aktif sürüş yok"; ayrinti = sonSurus } else {
                val durdu = a.optBoolean("duraklatildi")
                val bitis = if (durdu) zaman(a.optString("duraklatma_basladi")) else System.currentTimeMillis()
                val gecen = (bitis - zaman(a.optString("baslangic")) - a.optLong("duraklanan_ms") - a.optLong("kapali_ms")).coerceAtLeast(0)
                val son = dosya(c).lastModified()
                val bayat = !durdu && System.currentTimeMillis() - son > 120_000
                val km = a.optDouble("mesafe", 0.0) / 1000
                baslik = if (durdu) "Duraklatıldı" else if (bayat) "Kayıt durmuş olabilir" else "Sürüş aktif"
                buyuk = "%.1f km".format(km)
                v.setViewVisibility(R.id.zaman, View.VISIBLE)
                v.setChronometer(R.id.zaman, SystemClock.elapsedRealtime() - gecen, null, !durdu && !bayat)
                ayrinti = "Ort. %.1f km/sa · %s".format(if (gecen > 0) km * 3_600_000 / gecen else 0.0, bicim("HH:mm", son))
                hedef = "sur"; buton("Sürüş ekranı")
            }
            2 -> {
                val g = toplam(c, bicim("yyyy-MM-dd", System.currentTimeMillis()))
                val h = toplam(c, haftaBasi())
                baslik = "Bugün"; buyuk = "%.1f km".format(g.first); hedef = "istatistik"
                ayrinti = if (gecmis(c).isEmpty()) "İlk sürüşünü kaydet" else
                    (if (genis) "${g.third} sürüş · ${sure(g.second)}\n" else "") +
                    "Hafta: %.1f km · %d sürüş".format(h.first, h.third) + (if (genis) " · ${sure(h.second)}" else "")
            }
            else -> {
                val h = oku(c, "hedef_km")?.toDoubleOrNull() ?: 0.0
                baslik = "Haftalık hedef"; hedef = "hedef"
                if (h <= 0) ayrinti = "Bir sürüş hedefi belirle" else {
                    val km = toplam(c, haftaBasi()).first
                    val yuzde = (km * 100 / h).toInt()
                    buyuk = "%$yuzde"
                    v.setViewVisibility(R.id.bar, View.VISIBLE); v.setProgressBar(R.id.bar, 100, yuzde.coerceAtMost(100), false)
                    ayrinti = if (km >= h) "Hedef tamam! %.1f / %.0f km".format(km, h) else "%.1f / %.0f km · Kalan %.1f km".format(km, h, h - km)
                }
            }
        }
        yaz(R.id.baslik, baslik); yaz(R.id.buyuk, buyuk); yaz(R.id.ayrinti, ayrinti)
        v.setTextColor(R.id.buyuk, 0xFF4D83C5.toInt())
        v.setOnClickPendingIntent(R.id.kok, ac(c, hedef)); v.setOnClickPendingIntent(R.id.buton, ac(c, hedef))
        m.updateAppWidget(id, v)
    }

    private fun alarm(c: Context) = PendingIntent.getBroadcast(c, 7, Intent(c, Alici::class.java).setAction("hatirlat"),
        PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)

    fun kur(c: Context) {
        val am = c.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        am.cancel(alarm(c))
        if (oku(c, "hat") != "1") return
        val gunler = (oku(c, "hat_gun") ?: "2,6").split(",").mapNotNull { it.toIntOrNull() }
        val s = (oku(c, "hat_saat") ?: "18:00").split(":").map { it.toInt() }
        for (i in 0..7) {
            val t = Calendar.getInstance()
            t.add(Calendar.DAY_OF_MONTH, i)
            t.set(Calendar.HOUR_OF_DAY, s[0]); t.set(Calendar.MINUTE, s[1]); t.set(Calendar.SECOND, 0)
            if ((t.get(Calendar.DAY_OF_WEEK) + 5) % 7 + 1 in gunler && t.timeInMillis > System.currentTimeMillis() + 60_000) {
                am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, t.timeInMillis, alarm(c)); return
            }
        }
    }
}

open class Arac(private val tur: Int) : AppWidgetProvider() {
    override fun onUpdate(c: Context, m: AppWidgetManager, ids: IntArray) = ids.forEach { Yerel.ciz(c, m, it, tur) }
    override fun onAppWidgetOptionsChanged(c: Context, m: AppWidgetManager, id: Int, o: Bundle) = Yerel.ciz(c, m, id, tur)
}
class HizliWidget : Arac(0)
class CanliWidget : Arac(1)
class IstatistikWidget : Arac(2)
class HedefWidget : Arac(3)

class Alici : BroadcastReceiver() {
    override fun onReceive(c: Context, i: Intent) {
        if (i.action == "hatirlat" && Yerel.aktif(c) == null)
            Yerel.bildir(c, 2, "Kadansas", "Bugün biraz pedal çevirmeye ne dersin?", "sur")
        Yerel.kur(c)
        Ikon.uygula(c)
    }
}
