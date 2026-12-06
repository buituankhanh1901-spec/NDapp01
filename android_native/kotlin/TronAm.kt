package com.dichsongngu.dich_song_ngu

import kotlin.math.log10
import kotlin.math.roundToInt
import kotlin.math.sqrt

/** BỘ CHỈNH ÂM THANH – phần tính toán thuần (có bài kiểm tra).
 *  Cột 1 = tiếng gốc (luồng nhạc/video của máy), cột 2 = giọng dịch (luồng riêng "báo thức").
 *  Hai luồng khác nhau nên chỉnh cột này không kéo theo cột kia. */
object TronAm {
    const val SAN_DB = -60.0      // dưới mức này coi như im lặng (vạch đo = 0)

    /** Mức âm của 1 khung 16-bit → 0..1 cho vạch đo (theo dB, giống mắt nghe của người). */
    fun mucTuMau(mau: ShortArray, n: Int): Float {
        if (n <= 0) return 0f
        var s = 0.0; for (i in 0 until n) s += mau[i] * mau[i].toDouble()
        return mucTuRms(sqrt(s / n) / 32768.0)
    }

    fun mucTuRms(rms: Double): Float {
        if (rms <= 0) return 0f
        val db = 20 * log10(rms)
        return ((db - SAN_DB) / -SAN_DB).coerceIn(0.0, 1.0).toFloat()
    }

    /** Visualizer trả RMS theo milli-bel (-9600 = im lặng, 0 = to nhất) → 0..1. */
    fun mucTuMilliBel(mb: Int): Float = ((mb / 100.0 - SAN_DB) / -SAN_DB).coerceIn(0.0, 1.0).toFloat()

    /** % (0..1) → nấc âm lượng của máy (0..max). Kéo lên trên 0 thì ít nhất là 1 nấc. */
    fun nac(phan: Float, max: Int): Int {
        if (max <= 0) return 0
        val v = (phan.coerceIn(0f, 1f) * max).roundToInt()
        return if (phan > 0.001f && v == 0) 1 else v
    }

    fun phan(nac: Int, max: Int): Float = if (max <= 0) 0f else (nac.toFloat() / max).coerceIn(0f, 1f)

    /** Làm mượt vạch đo: lên nhanh, xuống chậm (dễ nhìn). */
    fun muot(cu: Float, moi: Float): Float = if (moi > cu) moi else cu * 0.82f + moi * 0.18f
}
