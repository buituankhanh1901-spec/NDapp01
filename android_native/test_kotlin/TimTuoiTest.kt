package com.dichsongngu.dich_song_ngu

import org.junit.Assert.assertEquals
import org.junit.Test

/** 1.9.7 TB2: bản không dấu dùng khi YouTube đòi xác nhận tuổi. */
class TimTuoiTest {
    @Test fun boDau() {
        assertEquals("linh nam chich quai", NguonYoutube.boDauTim("lĩnh nam chích quái"))
        assertEquals("Dai Viet su ky", NguonYoutube.boDauTim("Đại Việt sử ký"))
        assertEquals("abc 123", NguonYoutube.boDauTim("abc 123"))
    }
}

/** 1.9.7 A7: video không có giờ từng chữ → lồng tiếng không lấy lại phụ đề, trả ngay. */
class KhongTuTest {
    @Test fun coDauKhong_traNgay() {
        val d = kotlin.io.path.createTempDirectory("tu").toFile()
        PhuDeYoutube.tepKhongTu(d, "abcdefghijk").writeText("")
        val t0 = System.currentTimeMillis()
        assertEquals(0, PhuDeYoutube.layTu("abcdefghijk", "en", d).size)
        org.junit.Assert.assertTrue(System.currentTimeMillis() - t0 < 1000)
    }
}
