package com.dichsongngu.dich_song_ngu

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

/** 1.9.8 BoDoiLink: đổi link khi đang phát bị 403 (DL1–DL5). */
class DoiLink403Test {
    private val cuHinh = "https://rr1.googlevideo.com/videoplayback?itag=248&expire=1&sig=cu"
    private val cuTieng = "https://rr1.googlevideo.com/videoplayback?itag=251&xtags=lang%3Dvi&sig=cu"
    private val moiHinh = "https://rr2.googlevideo.com/videoplayback?itag=248&expire=2&sig=moi"
    private val moiTiengVi = "https://rr2.googlevideo.com/videoplayback?itag=251&xtags=lang%3Dvi&sig=moi"
    private val moiTiengEn = "https://rr2.googlevideo.com/videoplayback?itag=251&xtags=lang%3Den&sig=moi"

    @Test fun DL1_DL2_doiDungItagVaRanhTieng_doanSauDungLuonLinkMoi() {
        val bo = BoDoiLink({ listOf(moiTiengEn, moiHinh, moiTiengVi) })
        assertEquals(moiHinh, bo.layMoi(cuHinh))
        assertEquals(moiTiengVi, bo.layMoi(cuTieng))
        assertEquals(moiHinh, bo.thay(cuHinh))
        assertEquals("https://khac", bo.thay("https://khac"))
    }

    @Test fun DL3_hinhVaTiengCung403_layThongTinMotLan() {
        var lan = 0
        val bo = BoDoiLink({ lan++; listOf(moiHinh, moiTiengVi) })
        bo.layMoi(cuHinh); bo.layMoi(cuTieng)
        assertEquals(1, lan)
    }

    @Test fun DL4_khongDoiDuoc_traNull() {
        assertNull(BoDoiLink({ throw java.io.IOException("mạng") }).layMoi(cuHinh))
        assertNull(BoDoiLink({ listOf(moiTiengVi) }).layMoi(cuHinh))                // không có itag 248
        assertNull(BoDoiLink({ listOf(cuHinh) }).layMoi(cuHinh))                    // link mới y như cũ
        assertNull(BoDoiLink({ listOf(moiHinh) }).layMoi("https://x/khong-itag"))
    }

    @Test fun DL2_linkMoiLaiBi403_sau20Giay_doiTiep_vaKhoaCuTroToiLinkMoiNhat() {
        var t = 0L
        var so = 0
        val bo = BoDoiLink({ so++; listOf("https://r/videoplayback?itag=248&sig=$so") }, bayGio = { t })
        val l1 = bo.layMoi(cuHinh)!!
        t += 60_000
        val l2 = bo.layMoi(l1)!!
        assertEquals("https://r/videoplayback?itag=248&sig=2", l2)
        assertEquals(l2, bo.thay(cuHinh))
        assertEquals(l2, bo.thay(l1))
    }

    @Test fun DL5_toiDa20LanLay() {
        var t = 0L
        var so = 0
        val bo = BoDoiLink({ so++; listOf("https://r/videoplayback?itag=248&sig=$so") }, bayGio = { t })
        var l = cuHinh
        repeat(25) { t += 30_000; bo.layMoi(l)?.let { l = it } }
        assertEquals(20, so)
        assertEquals(20, bo.soLanLay)
    }
}
