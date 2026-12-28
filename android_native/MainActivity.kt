package __PKG__

import android.content.Intent
import android.os.Build
import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var hedef: String? = null
    override fun onCreate(b: Bundle?) { hedef = intent?.getStringExtra("ac"); super.onCreate(b) }
    override fun onNewIntent(i: Intent) { super.onNewIntent(i); setIntent(i); hedef = i.getStringExtra("ac") }
    override fun configureFlutterEngine(e: FlutterEngine) {
        super.configureFlutterEngine(e)
        MethodChannel(e.dartExecutor.binaryMessenger, "kadansas/yerel").setMethodCallHandler { m, r ->
            when (m.method) {
                "ac" -> { r.success(hedef); hedef = null; intent?.removeExtra("ac") }
                "yenile" -> { Yerel.yenile(applicationContext); r.success(null) }
                "kur" -> {
                    if (Build.VERSION.SDK_INT >= 33) requestPermissions(arrayOf("android.permission.POST_NOTIFICATIONS"), 1)
                    Yerel.kur(applicationContext); Yerel.yenile(applicationContext); r.success(null)
                }
                else -> r.notImplemented()
            }
        }
    }
}
