package com.dichsongngu.dich_song_ngu

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class VongGiongTest {
    @Test fun v1_gemini_tuDong_coDuPhongCungGioi_vaGiongMayCuoi() {
        val v = VongGiong.vong("gem:Kore", 5, true)
        assertEquals(listOf("gem:Kore", "gem:Aoede", "gem:Leda", "may:0"), v)
        val n = VongGiong.vong("gem:Puck", 5, true)
        assertEquals(listOf("gem:Puck", "gem:Charon", "gem:Fenrir", "may:0"), n)
    }

    @Test fun v1_giongMay_tuDong_kemGiongMayKeBen() {
        assertEquals(listOf("may:2", "may:3"), VongGiong.vong("may:2", 5, true))
        assertEquals(listOf("may:4", "may:0"), VongGiong.vong("may:4", 5, true))
        assertEquals(listOf("may:0"), VongGiong.vong("may:0", 1, true))
    }

    @Test fun v1_tatTuDong_chiGiongChon_vaMaLaThanhGiongMay0() {
        assertEquals(listOf("gem:Kore"), VongGiong.vong("gem:Kore", 5, false))
        assertEquals(listOf("may:0"), VongGiong.vong("rac", 5, false))
        assertTrue(VongGiong.vong("gem:Kore", 0, true).last() == "may:0")
    }

    @Test fun v2_ban_theoBac_vaHetBanKhiThanhCong() {
        val b = VongGiong.TheoDoiBan()
        b.ban("gem:Kore", 0)
        assertTrue(b.dangBan("gem:Kore", 29_999)); assertFalse(b.dangBan("gem:Kore", 30_000))
        b.ban("gem:Kore", 30_000)
        assertTrue(b.dangBan("gem:Kore", 149_999)); assertFalse(b.dangBan("gem:Kore", 150_000))
        b.ok("gem:Kore"); b.ban("gem:Kore", 200_000)
        assertFalse("thành công thì về bậc đầu (30s)", b.dangBan("gem:Kore", 230_000))
    }

    @Test fun v3v4_thuLanLuot() {
        val v = VongGiong.vong("gem:Kore", 5, true)
        val b = VongGiong.TheoDoiBan()
        assertEquals(v, VongGiong.thuLanLuot(v, b, 0, 20_000, true, true))
        assertEquals("sát giờ → chỉ giọng máy", listOf("may:0"), VongGiong.thuLanLuot(v, b, 0, 3_000, true, true))
        assertEquals("không khoá → chỉ giọng máy", listOf("may:0"), VongGiong.thuLanLuot(v, b, 0, 20_000, true, false))
        b.ban("gem:Kore", 0)
        assertEquals(listOf("gem:Aoede", "gem:Leda", "may:0"), VongGiong.thuLanLuot(v, b, 1_000, 20_000, true, true))
        assertEquals("tắt tự động: sát giờ vẫn thử giọng mạng", listOf("gem:Leda"), VongGiong.thuLanLuot(listOf("gem:Leda"), b, 0, 1_000, false, true))
    }

    @Test fun v5_vongTuDat() {
        assertEquals(listOf("gem:Kore", "may:1"), VongGiong.vongTuDat(listOf("gem:Kore", "may:1", "gem:Puck", "may:0"), 5))
        assertEquals("không có giọng máy → thêm may:0", listOf("gem:Kore", "gem:Puck", "may:0"), VongGiong.vongTuDat(listOf("gem:Kore", "gem:Puck"), 5))
        assertEquals("mã sai, trùng, giọng máy ngoài số máy có", listOf("gem:Kore", "may:2"), VongGiong.vongTuDat(listOf("rac", "gem:Kore", "gem:Kore", "may:9", "may:2"), 3))
        assertEquals(listOf("may:0"), VongGiong.vongTuDat(emptyList(), 1))
    }

    @Test fun v6_hetLuotCaKhoa() {
        val b = VongGiong.TheoDoiBan()
        b.ban(VongGiong.CA_KHOA, 0)
        assertTrue(b.dangBan("gem:Kore", 1_000)); assertTrue(b.dangBan("gem:Puck", 1_000)); assertFalse(b.dangBan("may:0", 1_000))
        val v = listOf("gem:Kore", "gem:Aoede", "may:0")
        assertEquals(listOf("may:0"), VongGiong.thuLanLuot(v, b, 1_000, 20_000, true, true))
        b.ok("gem:Kore"); assertFalse(b.dangBan("gem:Puck", 1_000))
    }
}
