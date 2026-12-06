package com.dichsongngu.dich_song_ngu

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class HangDocTest {
    @Test fun ranh_thiDocNgay() {
        val h = HangDoc<String>()
        assertEquals("câu 1", h.them("câu 1"))
    }

    @Test fun dangBan_thiChoRoiDocTiep() {
        val h = HangDoc<String>()
        h.them("câu 1")
        assertNull(h.them("câu 2"))
        assertEquals("câu 2", h.xong())
        assertNull(h.xong())
        assertEquals("câu 3", h.them("câu 3"))   // hết hàng thì lại đọc ngay
    }

    @Test fun nhieuCauDenDon_chiGiuCauMoiNhat() {
        val h = HangDoc<String>()
        h.them("câu 1"); h.them("câu 2"); h.them("câu 3"); h.them("câu 4")
        assertEquals("câu 4", h.xong())
        assertEquals(2, h.daBo)
    }

    @Test fun cauRong_boQua() {
        assertNull(HangDoc<String>().them("  "))
    }
}
