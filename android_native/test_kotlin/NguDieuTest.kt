package com.dichsongngu.dich_song_ngu

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import kotlin.math.PI
import kotlin.math.sin
import kotlin.random.Random

class NguDieuTest {
    @Test fun tachTheCamXuc() {
        val (cx, s) = NguDieu.tachCamXuc("[vui] Chào mọi người!")
        assertEquals(NguDieu.CamXuc.VUI, cx); assertEquals("Chào mọi người!", s)
        assertEquals(NguDieu.CamXuc.NGAC_NHIEN, NguDieu.tachCamXuc("[ngac nhien] Thật sao?").first)
        assertEquals(NguDieu.CamXuc.BINH_THUONG, NguDieu.tachCamXuc("[lạ] Ừ.").first)
        assertEquals("Ừ.", NguDieu.tachCamXuc("[lạ] Ừ.").second)
    }

    @Test fun khongCoThe_doanTheoDauCau() {
        assertEquals(NguDieu.CamXuc.HOI, NguDieu.tachCamXuc("Bạn đi đâu vậy?").first)
        assertEquals(NguDieu.CamXuc.HAO_HUNG, NguDieu.tachCamXuc("Tuyệt quá!").first)
        assertEquals(NguDieu.CamXuc.BINH_THUONG, NguDieu.tachCamXuc("Tôi về nhà.").first)
    }

    /** Giọng giả có hài âm + nhiễu: 120 Hz (nam) và 220 Hz (nữ). */
    private fun giong(hz: Double, n: Int = 1600, sr: Int = 16000, nhieu: Double = 600.0): ShortArray {
        val r = Random(hz.toInt())
        return ShortArray(n) { i ->
            val t = i.toDouble() / sr
            val v = 6000 * sin(2 * PI * hz * t) + 3000 * sin(2 * PI * 2 * hz * t) + 1500 * sin(2 * PI * 3 * hz * t) + r.nextDouble(-nhieu, nhieu)
            v.toInt().toShort()
        }
    }

    @Test fun uocLuongCaoDo_dungKhoang() {
        val nam = NguDieu.caoDo(giong(120.0), 1600, 16000)!!
        val nu = NguDieu.caoDo(giong(220.0), 1600, 16000)!!
        assertTrue("nam=$nam", nam in 110f..130f)
        assertTrue("nu=$nu", nu in 205f..235f)
        assertNull(NguDieu.caoDo(ShortArray(1600), 1600, 16000))                       // im lặng
        val r = Random(1); val on = ShortArray(1600) { r.nextInt(-8000, 8000).toShort() }
        assertNull(NguDieu.caoDo(on, 1600, 16000))                                     // tiếng ồn
    }

    @Test fun doanNamNu_theoTrungVi() {
        val g = NguDieu.GiongNguoiNoi()
        listOf(118f, 125f, null, 240f, 121f, 130f).forEach { g.them(it) }     // 1 khung lạc (240) không làm sai
        assertEquals("nam", g.ketQua())
        g.xoa(); listOf(210f, 230f, 225f, 215f).forEach { g.them(it) }
        assertEquals("nu", g.ketQua())
        g.xoa(); g.them(200f); assertNull(g.ketQua())                           // chưa đủ dữ liệu
    }

    @Test fun xepHangMoHinh_groqThucTe() {
        val ds = listOf("allam-2-7b", "whisper-large-v3", "openai/gpt-oss-20b", "meta-llama/llama-guard-4-12b", "openai/gpt-oss-120b",
            "qwen/qwen3.6-27b", "playai-tts", "groq/compound-mini", "meta-llama/llama-4-maverick-17b-128e-instruct")
        val x = NguDieu.xepHang(ds)
        assertEquals("openai/gpt-oss-120b", x.first())
        assertTrue(x.none { it.contains("whisper") || it.contains("tts") || it.contains("guard") })
        assertEquals("allam-2-7b", x.last())
        assertTrue(NguDieu.laNho("allam-2-7b") && !NguDieu.nenDung("allam-2-7b"))
    }
}
