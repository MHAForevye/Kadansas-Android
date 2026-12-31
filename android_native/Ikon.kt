package __PKG__

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import java.util.Calendar

/** Uygulama simgesini güne göre değiştirir (manifestteki activity-alias'lar). */
object Ikon {
    private const val NORMAL = "IkonKrem"
    private val ikonlar = mapOf("" to NORMAL, "yilbasi" to "IkonLacivert", "ramazan" to "IkonYesil")

    fun uygula(c: Context) {
        gunlukAlarm(c)
        // Sürüş sırasında simgeye dokunma: bazı telefonlar uygulamayı kapatabiliyor.
        if (Yerel.aktif(c) != null) return
        val secili = ikonlar[OzelGun.bul(OzelGun.bugun())] ?: NORMAL
        // Önce yenisi açılır, sonra eskiler kapanır; menüde hep bir simge kalır.
        ayarla(c, secili, true)
        ikonlar.values.filter { it != secili }.forEach { ayarla(c, it, false) }
    }

    private fun ayarla(c: Context, ad: String, acik: Boolean) {
        val pm = c.packageManager
        val bilesen = ComponentName(c.packageName, "__PKG__.$ad")
        val durum = pm.getComponentEnabledSetting(bilesen)
        val suAn = if (durum == PackageManager.COMPONENT_ENABLED_STATE_DEFAULT) ad == NORMAL
            else durum == PackageManager.COMPONENT_ENABLED_STATE_ENABLED
        if (suAn == acik) return
        pm.setComponentEnabledSetting(bilesen,
            if (acik) PackageManager.COMPONENT_ENABLED_STATE_ENABLED
            else PackageManager.COMPONENT_ENABLED_STATE_DISABLED,
            PackageManager.DONT_KILL_APP)
    }

    /** Uygulama açılmasa da simge değişsin diye gece yarısından sonra uyanır. */
    private fun gunlukAlarm(c: Context) {
        val t = Calendar.getInstance()
        t.add(Calendar.DAY_OF_MONTH, 1)
        t.set(Calendar.HOUR_OF_DAY, 0); t.set(Calendar.MINUTE, 5); t.set(Calendar.SECOND, 0)
        val is_ = PendingIntent.getBroadcast(c, 8, Intent(c, Alici::class.java).setAction("ikon"),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
        (c.getSystemService(Context.ALARM_SERVICE) as AlarmManager)
            .setAndAllowWhileIdle(AlarmManager.RTC, t.timeInMillis, is_)
    }
}
