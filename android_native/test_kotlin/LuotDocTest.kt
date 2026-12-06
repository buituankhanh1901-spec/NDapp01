package com.dichsongngu.dich_song_ngu

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

/** 1.6.1: lỗi đọc chồng câu khi tắt rồi bật loa nhanh (hộp đen 24/11 lúc 14:34:04 và 14:34:10). */
class LuotDocTest {
    @Test fun tatLoa_cauCuKhongConHieuLuc() {
        val l = LuotDoc()
        val ve = l.hienTai
        assertTrue(l.conHieuLuc(ve))
        l.huy()
        assertFalse(l.conHieuLuc(ve))
        assertTrue(l.conHieuLuc(l.hienTai))
    }

    /** Diễn lại đúng tình huống: câu A đang tạo giọng → tắt loa → bật loa → câu B tới → giọng A tạo xong. */
    @Test fun tatBatLoaNhanh_khongPhatHaiCauCungLuc() {
        val l = LuotDoc(); val h = HangDoc<String>()
        val dangPhat = mutableListOf<String>()
        fun phat(cau: String, ve: Int) { if (l.conHieuLuc(ve)) dangPhat += cau }

        assertEquals("A", h.them("A")); val veA = l.hienTai            // A bắt đầu tạo giọng
        l.huy(); h.xoa()                                                 // bấm tắt loa
        assertEquals("B", h.them("B")); val veB = l.hienTai            // bật loa, câu B tới → đọc ngay
        phat("A", veA)                                                   // giọng A tạo xong (muộn)
        phat("B", veB)
        assertEquals(listOf("B"), dangPhat)                              // chỉ B được phát
        assertNull(h.them("C"))                                          // B đang đọc → C phải chờ, không chồng
    }
}
