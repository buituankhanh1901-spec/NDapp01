package com.dichsongngu.dich_song_ngu

import org.junit.Assert.assertEquals
import org.junit.Test

class ChongChanTest {
    @Test fun u8SangBase64() = assertEquals("YWJj", DoiPoToken.u8SangBase64("97,98,99"))
    @Test fun u8SangBase64KyTuWeb() = assertEquals("-_8=", DoiPoToken.u8SangBase64("251,255"))
    @Test fun chuoiSangU8() = assertEquals("new Uint8Array([97,98])", DoiPoToken.chuoiSangU8("ab"))
    @Test fun giaiMaToanVen() {
        val (u8, giay) = DoiPoToken.giaiMaToanVen("[\"YWJj\", 43200]")
        assertEquals("new Uint8Array([97,98,99])", u8); assertEquals(43200L, giay)
    }
    @Test fun loiJs() {
        assert(loiTuJs("SyntaxError: x") is WebViewHong)
        assert(loiTuJs("TypeError: y") is LoiPoToken)
    }
}
