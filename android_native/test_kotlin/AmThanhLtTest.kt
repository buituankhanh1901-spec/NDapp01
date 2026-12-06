package com.dichsongngu.dich_song_ngu

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import java.nio.ByteBuffer
import java.nio.ByteOrder
import kotlin.math.PI
import kotlin.math.sin

class AmThanhLtTest {
    private fun wav(mau: ShortArray, hz: Int): ByteArray {
        val b = ByteBuffer.allocate(44 + mau.size * 2).order(ByteOrder.LITTLE_ENDIAN)
        b.put("RIFF".toByteArray()).putInt(36 + mau.size * 2).put("WAVE".toByteArray())
        b.put("fmt ".toByteArray()).putInt(16).putShort(1).putShort(1).putInt(hz).putInt(hz * 2).putShort(2).putShort(16)
        b.put("data".toByteArray()).putInt(mau.size * 2)
        mau.forEach { b.putShort(it) }
        return b.array()
    }
    private fun song(n: Int, hz: Int) = ShortArray(n) { (8000 * sin(2 * PI * 220 * it / hz)).toInt().toShort() }

    @Test fun docWav() {
        val m = song(2400, 24000)
        val (ra, hz) = AmThanhLt.docWav(wav(m, 24000))!!
        assertEquals(24000, hz); assertEquals(m.toList(), ra.toList())
        assertNull(AmThanhLt.docWav(ByteArray(10)))
    }

    @Test fun coGian_ngan_lai_dung_ti_le_giu_cao_do() {
        val hz = 24000
        val m = song(hz * 2, hz)                       // 2 giây
        val r = AmThanhLt.coGian(m, hz, 1.2f)
        val ti = r.size.toDouble() / m.size
        assertTrue("dài còn ~1/1,2: $ti", ti in 0.80..0.86)
        // giữ cao độ: số lần đổi dấu mỗi giây vẫn ~ 2×220
        val doiDau = (1 until r.size).count { (r[it - 1] < 0) != (r[it] < 0) } * hz.toDouble() / r.size
        assertTrue("cao độ giữ ~440 lần/giây: $doiDau", doiDau in 400.0..480.0)
        assertEquals(m.toList(), AmThanhLt.coGian(m, hz, 1f).toList())
    }

    @Test fun catLang_boLangDauCuoi_chuaDem30ms() {
        val hz = 1000
        val p = ShortArray(1000) { i -> if (i in 300..599) 3000 else 10 }
        val c = AmThanhLt.catLang(p, hz)
        assertEquals(300 + 30 * 2, c.size)
        val lang = ShortArray(500)
        assertEquals(500, AmThanhLt.catLang(lang, hz).size)
    }
}
