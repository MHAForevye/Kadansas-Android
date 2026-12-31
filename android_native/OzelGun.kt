package __PKG__

import java.util.Calendar

/** Yılbaşı ve Ramazan günleri. İkon değişimi ve hediyeler aynı takvimi kullanır. */
object OzelGun {
    // İlk oruç – son oruç günü (bayram hariç), yyyyMMdd. Liste 2031 başında biter.
    // 2027 Diyanet takvimidir; sonraki yıllar yaklaşıktır, her yıl kontrol et.
    private val ramazanlar = listOf(
        20270208 to 20270308,
        20280128 to 20280225,
        20290116 to 20290213,
        20300105 to 20300203,
        20301226 to 20310123,
    )

    /** "ramazan", "yilbasi" (31 Aralık – 2 Ocak) ya da normal günlerde "". */
    fun bul(gun: Int): String = when {
        ramazanlar.any { gun >= it.first && gun <= it.second } -> "ramazan"
        gun % 10000 >= 1231 || gun % 10000 <= 102 -> "yilbasi"
        else -> ""
    }

    fun bugun(t: Calendar = Calendar.getInstance()): Int =
        t.get(Calendar.YEAR) * 10000 + (t.get(Calendar.MONTH) + 1) * 100 + t.get(Calendar.DAY_OF_MONTH)
}
