package com.dichsongngu.dich_song_ngu
import org.junit.Assert.*
import org.junit.Test
/** Gọi YouTube THẬT (cần mạng). Chạy: gradle test -Dthat=1 */
class NguonYoutubeTest {
    private val that = System.getProperty("that") == "1"
    @Test fun Y2_maVideo() {
        for (s in listOf("https://youtu.be/dQw4w9WgXcQ?t=10", "https://m.youtube.com/watch?v=dQw4w9WgXcQ&list=x", "https://www.youtube.com/shorts/dQw4w9WgXcQ", "dQw4w9WgXcQ", "xem nè https://youtube.com/watch?v=dQw4w9WgXcQ"))
            assertEquals(s, "dQw4w9WgXcQ", NguonYoutube.maVideo(s))
        assertNull(NguonYoutube.maVideo("https://example.com"))
        assertEquals("3 ngày trước", NguonYoutube.lucViet("3 days ago"))
        assertEquals("1 giờ trước", NguonYoutube.lucViet("1 hour ago"))
        assertEquals("Phát trực tiếp 2 tuần trước", NguonYoutube.lucViet("Streamed 2 weeks ago"))
        assertEquals("hôm qua", NguonYoutube.lucViet("hôm qua"))
    }
    @Test fun Y_that_timKiem_goiY_thinhHanh_luong() {
        if (!that) return
        val t = NguonYoutube.timKiem("diary of a ceo")
        println("TIM ${t.muc.size} tiep=${t.tiep} dau=${t.muc.take(2)}")
        assertTrue(t.muc.isNotEmpty())
        val t2 = NguonYoutube.timKiem("", t.tiep); println("TRANG2 ${t2.muc.size}")
        println("GOIY " + NguonYoutube.goiY("dựng phim").take(5))
        println("KIOSK " + org.schabi.newpipe.extractor.ServiceList.YouTube.kioskList.availableKiosks)
        val th = NguonYoutube.thinhHanh(); println("THINH HANH ${th.muc.size} ${th.muc.take(2)}")
        val p = NguonYoutube.layLuong(t.muc.first().id)
        println("LUONG ${p.ten} ${p.giay}s ${p.moTa()} dash=${p.hinh?.dash?.length}")
        assertNotNull(p.hinh?.dash ?: p.gop)
    }

    @org.junit.Test fun ngayIso() {
        val bayGio = java.time.Instant.parse("2026-12-07T12:00:00Z")
        org.junit.Assert.assertEquals("3 ngày trước", NguonYoutube.lucTuNgay("2026-12-04T02:02:05-08:00", bayGio))
        org.junit.Assert.assertEquals("2 tuần trước", NguonYoutube.lucTuNgay("2026-11-20", bayGio))
        org.junit.Assert.assertEquals(null, NguonYoutube.lucTuNgay("3 days ago", bayGio))
    }
}
