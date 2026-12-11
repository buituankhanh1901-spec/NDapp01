package com.dichsongngu.dich_song_ngu

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

/** 1.7.8 lỗi 5: đang có lượt tải khác thì chờ nó xong rồi làm tiếp, không bỏ yêu cầu. */
class MoHinhTest {
    @Test fun ranhThiGiuNgay() {
        var ngu = 0
        assertTrue(LuotTai.cho(giu = { true }, ngu = { ngu++ }))
        assertEquals(0, ngu)
    }

    @Test fun banThiChoRoiGiu() {
        var lan = 0; var gio = 0L
        assertTrue(LuotTai.cho(giu = { ++lan > 3 }, ngu = { gio += it }, bayGio = { gio }))
        assertEquals(4, lan)
    }

    @Test fun banQuaLauThiThoi() {
        var gio = 0L
        assertFalse(LuotTai.cho(giu = { false }, toiDaMs = 5_000, ngu = { gio += it }, bayGio = { gio }))
        assertTrue(gio >= 5_000)
    }
}
