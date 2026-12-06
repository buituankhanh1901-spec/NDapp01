package com.dichsongngu.dich_song_ngu

import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test
import kotlin.math.PI
import kotlin.math.sin

class TronAmTest {
    @Test fun mucAm_imLangVaToNhat() {
        assertEquals(0f, TronAm.mucTuMau(ShortArray(1600), 1600))
        val to = ShortArray(1600) { (32000 * sin(2 * PI * 440 * it / 16000.0)).toInt().toShort() }
        assertTrue(TronAm.mucTuMau(to, 1600) > 0.9f)
        val vua = ShortArray(1600) { (1000 * sin(2 * PI * 440 * it / 16000.0)).toInt().toShort() }
        val m = TronAm.mucTuMau(vua, 1600)
        assertTrue("vừa = $m", m in 0.4f..0.6f)          // ≈ -33 dB
    }

    @Test fun milliBel() {
        assertEquals(0f, TronAm.mucTuMilliBel(-9600))
        assertEquals(1f, TronAm.mucTuMilliBel(0))
        assertEquals(0.5f, TronAm.mucTuMilliBel(-3000), 0.001f)
    }

    @Test fun nacAmLuong() {
        assertEquals(0, TronAm.nac(0f, 15))
        assertEquals(1, TronAm.nac(0.02f, 15))            // kéo lên chút xíu vẫn có tiếng
        assertEquals(15, TronAm.nac(1f, 15))
        assertEquals(8, TronAm.nac(0.5f, 15))
        assertEquals(0.4f, TronAm.phan(6, 15), 0.001f)
    }

    @Test fun lamMuot() {
        assertEquals(0.9f, TronAm.muot(0.2f, 0.9f))       // lên ngay
        assertTrue(TronAm.muot(0.9f, 0f) in 0.7f..0.8f)   // xuống từ từ
    }
}
