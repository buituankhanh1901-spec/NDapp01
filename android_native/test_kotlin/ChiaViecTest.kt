package com.dichsongngu.dich_song_ngu

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import java.util.Collections

/** Bài kiểm tra cho ChiaViec.kt (khu AI + băm nhỏ, 1.6.4). Mã K… khớp danh sách lỗi đầu file. */
class ChiaViecTest {
    private fun cau(n: Int) = (0 until n).map { DichCaBai.Cau(it * 2000L, it * 2000L + 1900, "Sentence number $it here.") }
    private fun lan(ten: String, hang: Int = 1, rpm: Int = 0, tpm: Int = 0, rpd: Int = 0) =
        ChiaViec.Lan(ten, AiDich.CauHinh("openai", "https://$ten", "k", ten), hang, rpm, tpm, rpd)

    /** AI giả: dịch đúng mọi câu được hỏi. */
    private fun dichHet(nd: String): String {
        val so = Regex("""(?m)^(\d+)\. \[≤\d+] Sentence number (\d+) here\.$""").findAll(nd).map { it.groupValues[1] to "Câu số ${it.groupValues[2]} đây." }
        return "{\"dich\":{" + so.joinToString(",") { "\"${it.first}\":\"${it.second}\"" } + "}}"
    }
    private fun soCau(nd: String) = Regex("""(?m)^\d+\. \[≤""").findAll(nd).count()
    private val ok = DichCaBai.TraLoi(200, "")
    private val nhat = Collections.synchronizedList(mutableListOf<String>())
    private fun bo(ds: List<ChiaViec.Lan>, goi: (ChiaViec.Lan, String, String) -> DichCaBai.TraLoi, google: (List<String>) -> List<String>? = { null },
                   huy: (ChiaViec.Lan) -> Unit = {}, toiDaLuot: Long = ChiaViec.TOI_DA_LUOT_MS, duaSau: Long = ChiaViec.DUA_SAU_MS, choToiDa: Long = ChiaViec.CHO_TOI_DA) =
        ChiaViec.BoChia(ds, goi, google, ghi = { nhat += it }, huy = huy, toiDaLuotMs = toiDaLuot, duaSauMs = duaSau, choToiDa = choToiDa)

    // K1
    @Test fun K1_bamMiengNho_mieng_dauNhoHon() {
        val c = cau(25)
        val m = ChiaViec.bam(c, c.indices.toList())
        assertEquals(6, m[0].size); assertTrue(m.drop(1).all { it.size <= 10 }); assertEquals(c.indices.toList(), m.flatten())
        val dai = listOf(DichCaBai.Cau(0, 1, "x".repeat(1200)), DichCaBai.Cau(1, 2, "y"))
        assertEquals(listOf(listOf(0), listOf(1)), ChiaViec.bam(dai, listOf(0, 1)))
        assertEquals(listOf(listOf(0, 1), listOf(5)), ChiaViec.bam(c, listOf(0, 1, 5)))
    }

    // K2
    @Test fun K2_nganSach_luotPhut_tokenPhut_luotNgay() {
        val a = ChiaViec.NganSach(rpm = 2, tpm = 0, rpd = 0)
        assertEquals(0L, a.choPhep(0, 100)); a.ghi(0, 100); a.ghi(1000, 100)
        assertEquals(59_000L, a.choPhep(1000, 100)); assertEquals(0L, a.choPhep(60_000, 100))
        val b = ChiaViec.NganSach(rpm = 0, tpm = 8000, rpd = 0)
        b.ghi(0, 5000); b.ghi(10_000, 2500)
        assertEquals(0L, b.choPhep(20_000, 500)); assertEquals("phải đợi lượt 5000 trôi qua", 40_000L, b.choPhep(20_000, 3000))
        val to = ChiaViec.NganSach(0, 1000, 0); assertEquals("lượt to hơn hạn mức khi đang trống vẫn gửi được", 0L, to.choPhep(0, 5000))
        val d = ChiaViec.NganSach(0, 0, rpd = 1); d.ghi(0, 1); assertEquals(Long.MAX_VALUE, d.choPhep(10, 1))
    }

    // K3
    @Test fun K3_kiemHang() {
        assertNull(ChiaViec.kiemCau("We covered camera lenses.", "Chúng ta đã nói về ống kính.", 2000))
        assertNull(ChiaViec.kiemCau("Netflix.", "Netflix.", 1000))                                  // tên riêng ngắn giữ nguyên là đúng
        assertNull(ChiaViec.kiemCau("Steven Bartlett, The Diary Of A CEO.", "Steven Bartlett, The Diary Of A CEO.", 2000))   // câu toàn tên riêng
        assertEquals("rỗng", ChiaViec.kiemCau("Hello there friend.", "  ", 2000))
        assertNotNull(ChiaViec.kiemCau("We covered camera lenses.", "We covered camera lenses.", 2000))
        assertNotNull(ChiaViec.kiemCau("So we talked about the lens today.", "So we talked about the lens today okay", 3000))
        assertNull(ChiaViec.kiemCau("Steve Jobs and Bill Gates met Elon Musk.", "Steve Jobs và Bill Gates gặp Elon Musk.", 3000))
        assertNotNull(ChiaViec.kiemCau("Hi.", "Xin chào " + "rất ".repeat(40), 1000))
    }

    // K4
    @Test fun K4_nhieuLanChaySongSong() {
        val goi = Collections.synchronizedList(mutableListOf<String>())
        val b = bo(listOf(lan("A"), lan("B"), lan("C")), { l, _, nd -> goi += l.ten; Thread.sleep(200); DichCaBai.TraLoi(200, dichHet(nd)) })
        val c = cau(36); val bd = DichCaBai.BanDich(c)
        val t0 = System.currentTimeMillis()
        assertEquals(36, b.dich(bd, ChiaViec.bam(c, c.indices.toList()), "he", ""))
        val ms = System.currentTimeMillis() - t0
        assertTrue("4 miếng, 3 làn → ~2 vòng: ${ms}ms", ms < 750)
        assertEquals(setOf("A", "B", "C"), goi.toSet()); assertTrue(bd.boDich.all { it in setOf("A", "B", "C") })
        b.dong()
    }

    // K5
    @Test fun K5_lanYeuChiNhanKhiLanManhBan() {
        val goi = Collections.synchronizedList(mutableListOf<String>())
        val b = bo(listOf(lan("Yeu", hang = 2), lan("Manh")), { l, _, nd -> goi += l.ten; Thread.sleep(100); DichCaBai.TraLoi(200, dichHet(nd)) })
        val c = cau(6); val bd = DichCaBai.BanDich(c)
        b.dich(bd, ChiaViec.bam(c, c.indices.toList()), "he", "")
        assertEquals("1 miếng: chỉ làn mạnh", listOf("Manh"), goi.toList())
        goi.clear(); val c2 = cau(16); val bd2 = DichCaBai.BanDich(c2)
        bo(listOf(lan("Yeu", hang = 2), lan("Manh")), { l, _, nd -> goi += l.ten; Thread.sleep(100); DichCaBai.TraLoi(200, dichHet(nd)) })
            .dich(bd2, ChiaViec.bam(c2, c2.indices.toList()), "he", "")
        assertEquals("2 miếng: làn mạnh bận → làn yếu nhận miếng thứ 2", setOf("Manh", "Yeu"), goi.toSet())
        b.dong()
    }

    // K6
    @Test fun K6_429_nghiVaSangLanKhac() {
        val goi = Collections.synchronizedList(mutableListOf<String>())
        val b = bo(listOf(lan("A"), lan("B")), { l, _, nd -> goi += l.ten; if (l.ten == "A") DichCaBai.TraLoi(429, "", choMs = 30_000) else DichCaBai.TraLoi(200, dichHet(nd)) })
        val c = cau(16); val bd = DichCaBai.BanDich(c)
        assertEquals(16, b.dich(bd, ChiaViec.bam(c, c.indices.toList()), "he", ""))
        assertTrue(bd.boDich.all { it == "B" }); assertEquals("A nghỉ thì không gọi lại", 1, goi.count { it == "A" })
        b.dong()
    }

    // K7
    @Test fun K7_khoaSai_boLan() {
        val goi = Collections.synchronizedList(mutableListOf<String>())
        val b = bo(listOf(lan("A"), lan("B")), { l, _, nd -> goi += l.ten; Thread.sleep(20); if (l.ten == "A") DichCaBai.TraLoi(401, "bad") else DichCaBai.TraLoi(200, dichHet(nd)) })
        val c = cau(36); val bd = DichCaBai.BanDich(c)
        b.dich(bd, ChiaViec.bam(c, c.indices.toList()), "he", "")
        assertEquals(1, goi.count { it == "A" }); assertTrue(bd.boDich.all { it == "B" }); b.dong()
    }

    // K8
    @Test fun K8_traThieu_phanThieuSangLanKhac() {
        val b = bo(listOf(lan("A"), lan("B")), { l, _, nd ->
            if (l.ten == "A") DichCaBai.TraLoi(200, dichHet(nd).replace(Regex(""","?"2":"[^"]*""""), "")) else { Thread.sleep(50); DichCaBai.TraLoi(200, dichHet(nd)) } })
        val c = cau(4); val bd = DichCaBai.BanDich(c)
        assertEquals(4, b.dich(bd, listOf(listOf(0, 1, 2, 3)), "he", ""))
        assertEquals("A", bd.boDich[0]); assertEquals("B", bd.boDich[1]); assertEquals("A", bd.boDich[2]); b.dong()
    }

    // K3 + K9
    @Test fun K9_cauConTiengGoc_khongNhan_vaSaiDang_sangLanKhac() {
        val b = bo(listOf(lan("A"), lan("B")), { l, _, nd -> when (l.ten) {
            "A" -> DichCaBai.TraLoi(200, "{\"dich\":{\"1\":\"Sentence number 0 here.\"}}")
            else -> { Thread.sleep(30); DichCaBai.TraLoi(200, dichHet(nd)) } } })
        val c = cau(1); val bd = DichCaBai.BanDich(c)
        b.dich(bd, listOf(listOf(0)), "he", "")
        assertEquals("B", bd.boDich[0]); assertTrue(nhat.any { it.contains("không nhận") }); b.dong()
        val b2 = bo(listOf(lan("A"), lan("B")), { l, _, nd -> if (l.ten == "A") DichCaBai.TraLoi(200, "Xin lỗi!") else { Thread.sleep(30); DichCaBai.TraLoi(200, dichHet(nd)) } })
        val bd2 = DichCaBai.BanDich(c); b2.dich(bd2, listOf(listOf(0)), "he", ""); assertEquals("B", bd2.boDich[0]); b2.dong()
    }

    // K10
    @Test fun K10_luotQuaGio_ngatVaSangLanKhac() {
        val biHuy = Collections.synchronizedList(mutableListOf<String>())
        val b = bo(listOf(lan("Cham"), lan("B")), { l, _, nd -> if (l.ten == "Cham") { Thread.sleep(2000); ok } else { Thread.sleep(30); DichCaBai.TraLoi(200, dichHet(nd)) } },
            huy = { biHuy += it.ten }, toiDaLuot = 300, duaSau = 60_000)
        val c = cau(1); val bd = DichCaBai.BanDich(c)
        val t0 = System.currentTimeMillis()
        b.dich(bd, listOf(listOf(0)), "he", "")
        assertTrue("${System.currentTimeMillis() - t0}ms", System.currentTimeMillis() - t0 < 900)
        assertEquals("B", bd.boDich[0]); assertTrue(biHuy.contains("Cham")); b.dong()
    }

    // K11
    @Test fun K11_hangTrong_lanRanhLamSongSong_aiXongTruocThang() {
        val biHuy = Collections.synchronizedList(mutableListOf<String>())
        val b = bo(listOf(lan("Cham"), lan("Nhanh")), { l, _, nd -> if (l.ten == "Cham") Thread.sleep(1500) else Thread.sleep(30); DichCaBai.TraLoi(200, dichHet(nd)) },
            huy = { biHuy += it.ten }, duaSau = 150)
        val c = cau(1); val bd = DichCaBai.BanDich(c)
        val t0 = System.currentTimeMillis()
        b.dich(bd, listOf(listOf(0)), "he", "")
        assertTrue("${System.currentTimeMillis() - t0}ms", System.currentTimeMillis() - t0 < 700)
        assertEquals("Nhanh", bd.boDich[0]); assertTrue(biHuy.contains("Cham")); assertTrue(nhat.any { it.contains("làm song song") }); b.dong()
    }

    // K12
    @Test fun K12_khongCoLan_dungGoogle_googleLoi_dungMLKit() {
        val b = ChiaViec.BoChia(emptyList(), { _, _, _ -> error("không gọi") }, { ds -> ds.map { if (it.contains("1")) "" else "G" } },
            mlkit = { "M" }, ghi = {})
        val c = cau(2); val bd = DichCaBai.BanDich(c)
        assertEquals(2, b.dich(bd, listOf(listOf(0, 1)), "he", ""))
        assertEquals(listOf("Google", "ML Kit"), bd.boDich.toList()); b.dong()
    }

    @Test fun K12b_moiLanNghiLau_khongChoMai_dungGoogle() {
        val b = bo(listOf(lan("A")), { _, _, _ -> DichCaBai.TraLoi(429, "", choMs = 3_600_000) }, google = { ds -> ds.map { "G" } }, choToiDa = 1000)
        val c = cau(2); val bd = DichCaBai.BanDich(c)
        val t0 = System.currentTimeMillis()
        assertEquals(2, b.dich(bd, listOf(listOf(0, 1)), "he", "")); assertTrue(System.currentTimeMillis() - t0 < 1500)
        assertEquals("Google", bd.boDich[0]); b.dong()
    }

    @Test fun K12c_thuQua4Luot_dungGoogle() {
        val dem = java.util.concurrent.atomic.AtomicInteger()
        val ds = (1..6).map { lan("L$it") }
        val b = bo(ds, { _, _, _ -> dem.incrementAndGet(); Thread.sleep(10); DichCaBai.TraLoi(500, "lỗi") }, google = { x -> x.map { "G" } })
        val bd = DichCaBai.BanDich(cau(1))
        b.dich(bd, listOf(listOf(0)), "he", ""); assertEquals(ChiaViec.TOI_DA_THU, dem.get()); assertEquals("Google", bd.boDich[0]); b.dong()
    }

    // K13
    @Test fun K13_bamDung_ngatNgay_khongGoogle() {
        val biHuy = Collections.synchronizedList(mutableListOf<String>())
        lateinit var b: ChiaViec.BoChia
        b = bo(listOf(lan("A")), { _, _, _ -> Thread.sleep(3000); ok }, google = { error("đã dừng") }, huy = { biHuy += it.ten })
        val bd = DichCaBai.BanDich(cau(1)); var kq = -1
        val th = Thread { kq = b.dich(bd, listOf(listOf(0)), "he", "") }.apply { start() }
        Thread.sleep(150); val t0 = System.currentTimeMillis(); b.dungNgay(); th.join(2000)
        assertFalse(th.isAlive); assertEquals(0, kq); assertTrue(System.currentTimeMillis() - t0 < 600); assertEquals(listOf("A"), biHuy.toList()); b.dong()
    }

    // K2 trong bộ chia: hết token/phút thì không gửi (không bị 429) mà nhường làn khác
    @Test fun K14_nganSachHet_nhuongLanKhac_vaLuuSauMoiMieng() {
        val goi = Collections.synchronizedList(mutableListOf<String>()); var luu = 0
        val b = bo(listOf(lan("Hep", tpm = 1200), lan("Rong")), { l, _, nd -> goi += l.ten; Thread.sleep(60); DichCaBai.TraLoi(200, dichHet(nd)) })
        val c = cau(36); val bd = DichCaBai.BanDich(c)
        b.dich(bd, ChiaViec.bam(c, c.indices.toList()), "x".repeat(600), "") { luu++ }
        assertEquals("làn hẹp chỉ gửi 1 lượt trong phút", 1, goi.count { it == "Hep" })
        assertTrue("lưu sau mỗi miếng: $luu", luu >= 4); b.dong()
    }

    // K15
    @Test fun K15_docLuot_gui2LanCungLuc_aiVeTruocDung() {
        val goi = Collections.synchronizedList(mutableListOf<String>())
        val b = bo(listOf(lan("Cham"), lan("Nhanh"), lan("Thu3")), { l, _, _ -> goi += l.ten
            if (l.ten == "Cham") Thread.sleep(1500)
            DichCaBai.TraLoi(200, "{\"thuat_ngu\":{\"Steven Bartlett\":\"Steven Bartlett\"},\"the_loai\":\"podcast\",\"xung_ho\":\"tôi/anh\"}") })
        val bd = DichCaBai.BanDich(listOf(DichCaBai.Cau(0, 1, "Steven Bartlett. Steven Bartlett.")))
        val t0 = System.currentTimeMillis()
        val r = b.docLuot(bd, "he")!!
        assertTrue(System.currentTimeMillis() - t0 < 700); assertEquals("tôi/anh", r.xungHo)
        assertEquals(setOf("Cham", "Nhanh"), goi.toSet()); b.dong()
    }

    @Test fun K15b_docLuotQuaGio_boQua() {
        val b = ChiaViec.BoChia(listOf(lan("A")), { _, _, _ -> Thread.sleep(2000); ok }, { null }, ghi = {}, toiDaDocLuotMs = 200)
        assertNull(b.docLuot(DichCaBai.BanDich(cau(1)), "he")); b.dong()
    }

    // K16
    @Test fun K16_uuTienChoDangXem() {
        val thuTu = Collections.synchronizedList(mutableListOf<Int>())
        lateinit var b: ChiaViec.BoChia
        b = bo(listOf(lan("A")), { _, _, nd -> Regex("""Sentence number (\d+)""").find(nd.substringAfter("Câu cần dịch"))!!.groupValues[1].toInt().let { thuTu += it }
            DichCaBai.TraLoi(200, dichHet(nd)) })
        val c = cau(30); val bd = DichCaBai.BanDich(c)
        b.uuTien(20)
        b.dich(bd, ChiaViec.bam(c, c.indices.toList()), "he", "")
        assertEquals("miếng chứa câu 21 làm trước", 16, thuTu.first()); b.dong()
    }

    // K18
    @Test fun K18_mieng_kemCauTruocSau_vaThuatNguMoi() {
        val nd = Collections.synchronizedList(mutableListOf<String>())
        val c = listOf(DichCaBai.Cau(0, 2000, "Sentence number 0 here."), DichCaBai.Cau(2000, 4000, "Sentence number 1 here about Nexora."), DichCaBai.Cau(4000, 6000, "Sentence number 2 here."))
        val b = bo(listOf(lan("A")), { _, _, x -> nd += x
            DichCaBai.TraLoi(200, if (nd.size == 1) "{\"dich\":{\"1\":\"Câu số 0 đây.\"},\"thuat_ngu\":{\"Nexora\":\"Nexora\"}}" else "{\"dich\":{\"1\":\"Câu số 1 đây.\",\"2\":\"Câu số 2 đây.\"}}") })
        val bd = DichCaBai.BanDich(c)
        b.dich(bd, listOf(listOf(0), listOf(1, 2)), "he", "")
        assertTrue(nd[0], nd[0].contains("Câu kế tiếp") && nd[0].contains("Sentence number 1 here about Nexora."))
        assertTrue(nd[1], nd[1].contains("Nexora = Nexora") && nd[1].contains("\"Sentence number 0 here.\" → \"Câu số 0 đây.\""))
        b.dong()
    }

    @Test fun K19_tokenThat_thaySoUoc_vaHeSoSuaDan() {
        val n = ChiaViec.NganSach(0, 8000, 0)
        n.ghi(0, 4000); n.ghi(0, 4000)
        assertTrue("ước 8000 thì đầy", n.choPhep(10, 1000) > 0)
        n.capNhat(0, 4000, 1000, -1, 0, 10)
        n.capNhat(0, 4000, 1000, -1, 0, 10)
        assertEquals("thật chỉ 2000 → còn chỗ, gửi ngay", 0L, n.choPhep(20, 1000))
        assertTrue("hệ số giảm dưới 1", n.heSo < 1.0)
        assertEquals("số thật lấy từ usage", 1234, DichCaBai.tokenThat("""{"usage":{"prompt_tokens":1000,"completion_tokens":234,"total_tokens":1234}}"""))
        assertEquals("Gemini gốc", 50, DichCaBai.tokenThat("""{"usageMetadata":{"totalTokenCount":50}}"""))
        assertEquals("không rõ", 0, DichCaBai.tokenThat("lỗi"))
    }

    @Test fun K20_mayChuBaoConItToken_choToiLucHoi() {
        val n = ChiaViec.NganSach(0, 0, 0)
        n.capNhat(0, 0, 0, 200, 7_500, 1_000)
        val c = n.choPhep(1_000, 1000)
        assertTrue("phải chờ khoảng 7,5 giây, được $c", c in 7_000..7_500)
        assertEquals("đã hồi thì gửi được", 0L, n.choPhep(9_000, 1000))
        assertEquals("lượt nhỏ vừa đủ thì không chờ", 0L, ChiaViec.NganSach(0, 0, 0).also { it.capNhat(0, 0, 0, 5000, 7_500, 0) }.choPhep(10, 1000))
    }

    @Test fun K21_503_nghi15GiayRoiSangLanKhac() {
        val b = bo(listOf(lan("A"), lan("B")), { l, _, nd -> if (l.ten == "A") DichCaBai.TraLoi(503, "overloaded") else DichCaBai.TraLoi(200, dichHet(nd)) })
        val c = cau(4); val bd = DichCaBai.BanDich(c)
        assertEquals(4, b.dich(bd, ChiaViec.bam(c, c.indices.toList()), "he", ""))
        assertTrue(nhat.toString(), nhat.any { "quá tải" in it && "nghỉ 15s" in it })
        b.dong()
    }

    @Test fun K22_hanChoTheoTocDoThuongNgayCuaLan() {
        assertEquals("chưa rõ → 40s", 40_000L, ChiaViec.hanCho(listOf(1200L)))
        assertEquals("Groq ~1s → tối thiểu 15s", 15_000L, ChiaViec.hanCho(listOf(800L, 1000L, 1500L)))
        assertEquals("làn chậm ~6s → 30s", 30_000L, ChiaViec.hanCho(listOf(5000L, 6000L, 7000L)))
        assertEquals("không quá 60s", 60_000L, ChiaViec.hanCho(listOf(20_000L, 30_000L)))
    }

    @Test fun K23_quaTaiLienTiep_nghiDaiDan() {
        assertEquals(listOf(15_000L, 30_000L, 60_000L, 60_000L), (1..4).map { ChiaViec.nghiQuaTai(it) })
    }

    @Test fun K23b_503_haiLanLien_nghi30s() {
        val b = bo(listOf(lan("A"), lan("B")), { l, _, nd -> if (l.ten == "A") DichCaBai.TraLoi(503, "overloaded") else DichCaBai.TraLoi(200, dichHet(nd)) })
        val c = cau(4); val bd = DichCaBai.BanDich(c)
        assertEquals(4, b.dich(bd, ChiaViec.bam(c, c.indices.toList()), "he", ""))
        assertTrue(nhat.toString(), nhat.any { "lần 1 liền" in it && "nghỉ 15s" in it })
        b.dong()
    }

    // ---------- 1.6.7.2 ----------
    @Test fun A_cauDao_quaTai2Lan_nghiHetVideo() {
        var goiA = 0
        var gio = 0L
        val b = ChiaViec.BoChia(listOf(lan("A"), lan("B")), { l, _, nd ->
            if (l.ten == "A") { goiA++; DichCaBai.TraLoi(503, "overloaded") } else { Thread.sleep(30); DichCaBai.TraLoi(200, dichHet(nd)) }
        }, { null }, bayGio = { gio += 400; gio }, ghi = { nhat += it })          // đồng hồ giả chạy nhanh: hết 15s nghỉ là A được thử lại
        val c = cau(120); val bd = DichCaBai.BanDich(c)
        assertEquals(120, b.dich(bd, ChiaViec.bam(c, c.indices.toList()), "he", ""))
        assertTrue(nhat.toString(), nhat.any { "Cầu dao: A" in it })
        assertTrue("sau cầu dao không gọi A nữa: $goiA", goiA <= 2)
        b.dong()
    }

    @Test fun C_lop1_AI_dichLai_cauGoogle1() {
        val b = bo(listOf(lan("A")), { _, _, nd -> DichCaBai.TraLoi(200, dichHet(nd)) })
        val c = cau(4); val bd = DichCaBai.BanDich(c)
        for (i in 0..2) { bd.dich[i] = "google $i"; bd.boDich[i] = DichCaBai.LOP1 }
        bd.dich[3] = "ai cũ"; bd.boDich[3] = "A"
        assertEquals(listOf(0, 1, 2), bd.chuaDich())
        assertEquals(1, bd.soAiDich); assertEquals(4, bd.soDaDich)
        assertEquals(3, b.dich(bd, ChiaViec.bam(c, bd.chuaDich()), "he", ""))
        assertTrue((0..2).all { bd.boDich[it] == "A" && !bd.dich[it].startsWith("google") })
        assertEquals("câu AI đã dịch giữ nguyên", "ai cũ", bd.dich[3])
        b.dong()
    }

    @Test fun C2_boLop1_xoaCauGoogle1_giuCauAi() {
        val bd = DichCaBai.BanDich((0 until 4).map { DichCaBai.Cau(it * 1000L, it * 1000L + 900, "s$it") })
        bd.dich[0] = "ai 0"; bd.boDich[0] = "deepseek"
        for (i in 1..2) { bd.dich[i] = "google $i"; bd.boDich[i] = DichCaBai.LOP1 }
        assertEquals(2, bd.boLop1())
        assertEquals(listOf("ai 0", "", "", ""), bd.dich.toList())
        assertEquals(listOf(1, 2, 3), bd.chuaDich())
    }
}
