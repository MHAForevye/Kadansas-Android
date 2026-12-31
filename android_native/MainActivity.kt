package __PKG__

import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var hedef: String? = null
    private var izinSonucu: MethodChannel.Result? = null
    override fun onRequestPermissionsResult(kod: Int, izinler: Array<out String>, sonuclar: IntArray) {
        super.onRequestPermissionsResult(kod, izinler, sonuclar) // eklentiler de bunu bekler
        if (kod == 2) { izinSonucu?.success(null); izinSonucu = null }
    }
    override fun onCreate(b: Bundle?) { hedef = intent?.getStringExtra("ac"); super.onCreate(b) }
    override fun onNewIntent(i: Intent) { super.onNewIntent(i); setIntent(i); hedef = i.getStringExtra("ac") }
    // Simge yalnız uygulama ekrandan ayrılınca değişir.
    override fun onStop() { super.onStop(); if (!isChangingConfigurations) Ikon.uygula(applicationContext) }
    override fun configureFlutterEngine(e: FlutterEngine) {
        super.configureFlutterEngine(e)
        MethodChannel(e.dartExecutor.binaryMessenger, "kadansas/yerel").setMethodCallHandler { m, r ->
            when (m.method) {
                "ac" -> { r.success(hedef); hedef = null; intent?.removeExtra("ac") }
                "bildirimIzni" -> {
                    val izin = "android.permission.POST_NOTIFICATIONS"
                    if (Build.VERSION.SDK_INT >= 33 && izinSonucu == null &&
                        checkSelfPermission(izin) != PackageManager.PERMISSION_GRANTED) {
                        izinSonucu = r
                        requestPermissions(arrayOf(izin), 2)
                    } else r.success(null)
                }
                "ozelGun" -> r.success(OzelGun.bul(OzelGun.bugun()))
                "yenile" -> { Yerel.yenile(applicationContext); r.success(null) }
                "kur" -> {
                    if (Build.VERSION.SDK_INT >= 33) requestPermissions(arrayOf("android.permission.POST_NOTIFICATIONS"), 1)
                    Yerel.kur(applicationContext); Yerel.yenile(applicationContext); r.success(null)
                }
                "arkaPlan" -> { moveTaskToBack(true); r.success(null) }
                "widget0", "widget1", "widget2", "widget3" ->
                    r.success(if (Yerel.sabitle(applicationContext, m.method.last() - '0')) "1" else "0")
                else -> r.notImplemented()
            }
        }
    }
}
