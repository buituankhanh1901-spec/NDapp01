package com.dichsongngu.dich_song_ngu

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class BoDichTest {
    // Mẫu đúng dạng Google trả về: mỗi phần tử là [bản dịch, câu gốc, ...]
    private val coNguCanh = """[[["Chúng tôi ngồi bên bờ sông.\n","We sat by the river bank.\n",null,null,10],["Nước rất trong.","The water was clear.",null,null,10]],null,"en"]"""
    private val haiCau = """[[["Chúng tôi đến bờ sông.\n","We went to the bank.\n",null,null,3],["Nó rất đẹp. ","It was beautiful. ",null,null,3],["Tôi thích nó.","I liked it.",null,null,3]],null,"en"]"""

    @Test fun boCauNguCanh_chiLayCauHienTai() {
        assertEquals("Nước rất trong.", BoDich.tachPhanCau(coNguCanh, coNguCanh = true))
    }

    @Test fun cauHienTaiCoNhieuDoan_ghepDu() {
        assertEquals("Nó rất đẹp. Tôi thích nó.", BoDich.tachPhanCau(haiCau, coNguCanh = true))
    }

    @Test fun khongNguCanh_layHet() {
        assertEquals("Chúng tôi ngồi bên bờ sông.\nNước rất trong.", BoDich.tachPhanCau(coNguCanh, coNguCanh = false))
    }

    @Test fun khongTimThayChoTach_traNull() {
        val s = """[[["Nước rất trong.","The water was clear.",null,null,10]],null,"en"]"""
        assertNull(BoDich.tachPhanCau(s, coNguCanh = true))
    }

    @Test fun boQuaDongPhienAm() {
        val s = """[[["Xin chào","Hello",null,null,1],[null,null,"sin chao"]],null,"en"]"""
        assertEquals("Xin chào", BoDich.tachPhanCau(s, coNguCanh = false))
    }

    @Test fun gomCau_mauNganChoGhep() {
        val g = GomCau(tuToiThieu = 5, choToiDaMs = 2000)
        assertNull(g.them("by the", 0))
        assertEquals("by the river bank today", g.them("river bank today", 500))
    }

    @Test fun gomCau_choLauQua_dichLuon() {
        val g = GomCau(tuToiThieu = 5, choToiDaMs = 2000)
        assertNull(g.them("hello there", 0))
        assertNull(g.nhip(1500))
        assertEquals("hello there", g.nhip(2100))
        assertNull(g.nhip(5000))
    }

    @Test fun gomCau_cauDuDai_dichNgay() {
        assertEquals("we sat by the river bank", GomCau().them("we sat by the river bank", 0))
    }

    @Test fun gomCau_tiengTrung_demKyTu() {
        val g = GomCau(tuToiThieu = 5, kyTu = true)
        assertNull(g.them("我们坐", 0))
        assertEquals("我们坐在河边看日落吧", g.them("在河边看日落吧", 300))
    }
}
