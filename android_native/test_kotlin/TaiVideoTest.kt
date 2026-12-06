package com.dichsongngu.dich_song_ngu

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class TaiVideoTest {
    @Test fun chiaKhuc_duKhuc_khongThieuByte() {
        val ds = TaiVideo.chiaKhuc(10, 4)
        assertEquals(listOf(0L to 3L, 4L to 7L, 8L to 9L), ds)
        assertEquals(10L, ds.sumOf { it.second - it.first + 1 })
    }
    @Test fun chiaKhuc_khongBietCo_traRong() { assertTrue(TaiVideo.chiaKhuc(-1).isEmpty()); assertTrue(TaiVideo.chiaKhuc(0).isEmpty()) }
    @Test fun chiaKhuc_vuaBang() { assertEquals(listOf(0L to 3L), TaiVideo.chiaKhuc(4, 4)) }
    @Test fun tenTep_boKyTuCam() {
        val t = TaiVideo.tenTep("A/B: \"C\"?*<>|\nD", "abc")
        assertFalse(Regex("[\\\\/:*?\"<>|\\n]").containsMatchIn(t.substringBefore(" [")))
        assertTrue(t.endsWith("[abc]"))
    }
    @Test fun tenTep_rong() { assertEquals("video [x]", TaiVideo.tenTep("  ", "x")) }
    @Test fun tenTep_dai() { assertTrue(TaiVideo.tenTep("a".repeat(300), "id").length <= 80 + 5) }
    @Test fun moTaChu_html() {
        assertEquals("Dòng 1\nDòng 2 & <3", NguonYoutube.moTaChu("Dòng 1<br>Dòng 2 &amp; &lt;3", true))
        assertEquals("<b>giữ</b>", NguonYoutube.moTaChu("<b>giữ</b>", false))
    }
}
