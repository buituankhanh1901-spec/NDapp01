package com.dichsongngu.dich_song_ngu

import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

class TuNoiTest {
    private val mau = javaClass.getResource("/json3_mau.json")!!.readText()

    // ---------- T ----------
    @Test fun t1t2_docJson3ThatCoGioTungChu() {
        val tu = TuNoi.docJson3(mau)
        assertTrue("có chữ", tu.size > 100)
        assertTrue("không chữ rỗng / xuống dòng", tu.none { it.chu.isBlank() || it.chu.contains('\n') })
        assertTrue("giờ tăng dần (T3)", tu.zipWithNext().all { (a, b) -> a.bd <= b.bd })
        val tb = tu.zipWithNext().map { (a, b) -> b.bd - a.bd }.sorted().let { it[it.size / 2] }
        assertTrue("khoảng giữa hai chữ 100–500ms (giờ từng chữ thật), được $tb", tb in 100..500)
    }

    @Test fun t1_boAAppendVaSuKienRong() {
        val s = """{"events":[{"tStartMs":0,"dDurationMs":5000,"id":1},{"tStartMs":1000,"segs":[{"utf8":"hello"},{"utf8":" world","tOffsetMs":400}]},
            {"tStartMs":1500,"aAppend":1,"segs":[{"utf8":"\n"}]},{"tStartMs":3000,"segs":[{"utf8":"\n"}]}]}"""
        assertEquals(listOf(TuNoi.Tu(1000, "hello"), TuNoi.Tu(1400, "world")), TuNoi.docJson3(s))
        assertEquals(emptyList<TuNoi.Tu>(), TuNoi.docJson3("không phải json"))
    }

    @Test fun t3_boChuTrung() {
        val s = """{"events":[{"tStartMs":1000,"segs":[{"utf8":"a"},{"utf8":"b","tOffsetMs":300}]},{"tStartMs":1000,"segs":[{"utf8":"a"}]}]}"""
        assertEquals(2, TuNoi.docJson3(s).size)
    }

    @Test fun t4_ketThucTruocQuangNgung() {
        val tu = listOf(TuNoi.Tu(0, "papers"), TuNoi.Tu(3000, "now"))
        val k = TuNoi.ketThuc(tu, 0)
        assertTrue("ước theo độ dài chữ, không kéo tới chữ sau: $k", k in 400..900)
        assertEquals(200L, TuNoi.ketThuc(listOf(TuNoi.Tu(0, "a"), TuNoi.Tu(200, "b")), 0))
    }

    // ---------- K ----------
    private val tuMau = listOf(
        TuNoi.Tu(10_300, "Imagine"), TuNoi.Tu(10_800, "you"), TuNoi.Tu(11_000, "made"), TuNoi.Tu(11_300, "this."),
        TuNoi.Tu(12_600, "Then"), TuNoi.Tu(12_900, "ask"), TuNoi.Tu(13_200, "how"), TuNoi.Tu(13_500, "they"), TuNoi.Tu(13_800, "tell"), TuNoi.Tu(14_100, "us."))

    @Test fun k1_khucBamChuDauChuCuoi() {
        val k = TuNoi.dungKhuc(listOf(DichCaBai.Cau(10_000, 16_000, "x")), listOf("Hãy tưởng tượng bạn làm ra nó."), tuMau)
        assertEquals(1, k.size)
        assertEquals(10_300L, k[0].bd)
        assertTrue("kết thúc ở cuối chữ cuối, không phải 16s: ${k[0].kt}", k[0].kt in 14_300..15_000)
    }

    @Test fun k2_khongCoChuThiDungGioCau() {
        val k = TuNoi.dungKhuc(listOf(DichCaBai.Cau(5_000, 8_000, "x")), listOf("Xin chào."), emptyList())
        assertEquals(TuNoi.Khuc(0, 0, 5_000, 8_000, "Xin chào."), k.single())
    }

    @Test fun k3_ranhVeBamQuangNgung() {
        val k = TuNoi.dungKhuc(listOf(DichCaBai.Cau(10_000, 16_000, "x")),
            listOf("Hãy tưởng tượng chính bạn đã làm ra nó. | Rồi tự hỏi họ kể cho ta bằng cách nào."), tuMau)
        assertEquals(2, k.size)
        assertEquals("vế 2 bắt đầu đúng chữ 'Then' sau quãng ngừng 1,3s", 12_600L, k[1].bd)
        assertEquals(k[0].kt, k[1].bd)
        assertEquals((0 to 1), k[0].thu to k[1].thu)
    }

    @Test fun k4k5_veTangDanVaSach() {
        val k = TuNoi.dungKhuc(listOf(DichCaBai.Cau(0, 2_000, "x")), listOf("[vui] Năm | sáu | bảy |  | tám"), emptyList())
        assertEquals(listOf("Năm", "sáu", "bảy", "tám"), k.map { it.vi })
        assertTrue(k.zipWithNext().all { (a, b) -> b.bd >= a.bd + 300 && a.kt == b.bd })
        assertTrue(k.all { it.kt - it.bd >= 300 })
    }

    @Test fun k_boCauChuaDich() {
        val k = TuNoi.dungKhuc(listOf(DichCaBai.Cau(0, 1_000, "a"), DichCaBai.Cau(1_000, 2_000, "b")), listOf("", "Có"), emptyList())
        assertEquals(1, k.single().cau)
    }

    // ---------- S ----------
    @Test fun s1_ngan_khongKeoCham() = assertEquals(TuNoi.TocDo(1f, 1_800, false), TuNoi.tocDo(800, 1_000, 3_000, 5_000))

    @Test fun s2_daiNhe_coVuaKhit() {
        val t = TuNoi.tocDo(2_200, 0, 2_000, 5_000)
        assertEquals(1.1f, t.toc, 0.001f); assertEquals(2_000L, t.ktDuKien); assertEquals(false, t.canRutGon)
    }

    @Test fun s3_tranNgan() {
        val t = TuNoi.tocDo(2_600, 0, 2_000, 5_000)      // 1,3 lần chỗ nói → tràn tới 2,8s, tốc độ ~1,0x
        assertTrue(t.toc in 1f..TuNoi.TOC_TOI_DA); assertTrue(t.ktDuKien in 2_001..2_800); assertEquals(false, t.canRutGon)
    }

    @Test fun s3_khucSauSatThiKhongTranQua() {
        val t = TuNoi.tocDo(2_300, 0, 2_000, 2_100)       // khúc sau bắt đầu 2,1s
        assertTrue("kết thúc trước khúc sau 60ms: ${t.ktDuKien}", t.ktDuKien <= 2_040)
    }

    @Test fun s4_quaDaiThiCanRutGon() {
        val t = TuNoi.tocDo(5_000, 0, 2_000, 3_000)
        assertEquals(TuNoi.TOC_TOI_DA, t.toc, 0.001f); assertEquals(true, t.canRutGon)
    }

    @Test fun soTiengRutGon() = assertEquals(14, TuNoi.soTiengRutGon(0, 5_000, 2_000, 4.5))

    // ---------- P ----------
    @Test fun p_lamGi() {
        assertEquals(TuNoi.Lam.BO_CHUA_CO_GIONG, TuNoi.lamGi(0, false, 3000))
        assertEquals(TuNoi.Lam.DOC_TU_DAU, TuNoi.lamGi(-20, true, 3000))
        assertEquals(TuNoi.Lam.DOC_TU_DAU, TuNoi.lamGi(250, true, 3000))
        assertEquals("vừa tua vào giữa, còn hơn nửa", TuNoi.Lam.DOC_TU_GIUA, TuNoi.lamGi(1200, true, 3000))
        assertEquals("còn chưa tới nửa thì bỏ", TuNoi.Lam.BO_QUA_MUON, TuNoi.lamGi(1600, true, 3000))
    }

    @Test fun p_vuaTua() {
        assertEquals(false, TuNoi.vuaTua(10_000, 20, 1f, 10_020))
        assertEquals("chạy 1,5x vẫn không phải tua", false, TuNoi.vuaTua(10_000, 200, 1.5f, 10_300))
        assertEquals(true, TuNoi.vuaTua(10_000, 20, 1f, 40_000))
        assertEquals("tua lùi", true, TuNoi.vuaTua(10_000, 20, 1f, 5_000))
    }

    @Test fun l21_tuaLucDangDem() {
        // hộp đen 1.6.9: chạm phụ đề 00:48 → 00:45, YouTube đệm lại nên trình phát không chạy → trước đây không nhận ra tua
        assertEquals("tua lùi lúc đang đệm", true, TuNoi.coTua(false, 48_000, 20, 1f, false, 45_000))
        assertEquals("tua tới lúc đang đệm", true, TuNoi.coTua(false, 45_000, 20, 1f, false, 50_000))
        assertEquals("tạm dừng đứng yên không phải tua", false, TuNoi.coTua(false, 45_000, 5_000, 1f, false, 45_000))
        assertEquals("vừa chạy vừa dừng (lệch 20ms) không phải tua", false, TuNoi.coTua(false, 45_000, 20, 1f, false, 45_020))
        assertEquals("trình phát báo tua → luôn là tua, kể cả tua gần 300ms", true, TuNoi.coTua(true, 45_300, 20, 1f, true, 45_000))
        assertEquals("lần đầu (chưa có vị trí trước) không phải tua", false, TuNoi.coTua(false, -1, 0, 1f, true, 45_000))
        assertEquals("chạy bình thường 1,5x", false, TuNoi.coTua(false, 10_000, 200, 1.5f, true, 10_300))
        assertEquals("00:45", TuNoi.gio(45_200)); assertEquals("01:05", TuNoi.gio(65_000))
    }

    @Test fun k6_veDoNghiaNoiSangSau() {
        val k = TuNoi.dungKhuc(listOf(DichCaBai.Cau(0, 6_000, "x")), listOf("Tôi không coi mình thuộc phe nào cả. | Tôi là một | người cơ hội về mặt thẩm mỹ."), emptyList())
        assertEquals(listOf("Tôi không coi mình thuộc phe nào cả.", "Tôi là một người cơ hội về mặt thẩm mỹ."), k.map { it.vi })
    }

    @Test fun h1_khucSauBatDauSom_cauTruocXongTruocDo() {
        val t = TuNoi.tocDo(2_300, 0, 2_000, 2_400, som = 200)
        assertTrue("xong trước 2400-200-60: ${t.ktDuKien}", t.ktDuKien <= 2_140)
    }

    @Test fun h2_tocToiDa13() {
        val t = TuNoi.tocDo(2_500, 0, 1_500, 2_000)      // cần ~1,28 → vẫn vừa, không cần rút gọn
        assertTrue(t.toc in 1.2f..1.3f); assertEquals(false, t.canRutGon)
    }

    @Test fun h3_cho_vaDuoiKip() {
        assertTrue(TuNoi.nenCho(400, 500)); assertTrue(!TuNoi.nenCho(900, 500)); assertTrue(!TuNoi.nenCho(300, 900)); assertTrue(!TuNoi.nenCho(0, 0))
        assertEquals(1f, TuNoi.tocDuoi(2_000, 0, 1f), 0.001f)
        assertEquals(1.2f, TuNoi.tocDuoi(2_000, 500, 1f), 0.001f)                   // cần 1,33 → chặn 1,2
        assertEquals(1.1f, TuNoi.tocDuoi(2_200, 200, 1f), 0.001f)
        assertEquals(1f, TuNoi.tocDuoi(2_000, 400, 1.3f), 0.001f)                   // đã ở 1,3 → không nhanh thêm
    }
}
