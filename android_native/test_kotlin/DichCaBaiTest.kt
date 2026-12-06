package com.dichsongngu.dich_song_ngu

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import java.io.File

/** Bài kiểm tra cho DichCaBai.kt (bản 1.6.2). Mã lỗi (G1, A3…) khớp danh sách ở đầu DichCaBai.kt. */
class DichCaBaiTest {
    private fun d(bd: Double, kt: Double, chu: String) = PhuDeYoutube.Doan((bd * 1000).toLong(), (kt * 1000).toLong(), chu)
    private fun skill(ten: String) = File("../../assets/$ten").let { if (it.exists()) it.readText() else File("assets/$ten").readText() }

    // ---------- G: gộp đoạn thành câu ----------
    @Test fun G1_boNhanNhacVaVoTay() {
        assertEquals("Hello there.", DichCaBai.lamSach("[Music] Hello there. ♪"))
        assertEquals("we go", DichCaBai.lamSach(">> we go (applause)"))
        assertEquals("", DichCaBai.lamSach("[Âm nhạc]"))
        val c = DichCaBai.gopCau(listOf(d(0.0, 2.0, "[Music]"), d(2.0, 4.0, "Hi everyone."), d(4.0, 5.0, "♪♪")))
        assertEquals(1, c.size); assertEquals("Hi everyone.", c[0].goc); assertEquals(2000L, c[0].bd)
    }

    @Test fun G2_gopDenDauCham() {
        val c = DichCaBai.gopCau(listOf(d(27.0, 30.0, "Now, let's talk about how the scenes are connected"), d(30.0, 31.5, "with scene transitions"),
            d(31.5, 33.0, "that move us through the story."), d(33.0, 36.0, "\"- See if you remember anything.\"")))
        assertEquals(2, c.size)
        assertEquals("Now, let's talk about how the scenes are connected with scene transitions that move us through the story.", c[0].goc)
        assertEquals(27000L, c[0].bd); assertEquals(33000L, c[0].kt)
        assertEquals("\"- See if you remember anything.\"", c[1].goc)
    }

    @Test fun G3_vietTatKhongPhaiHetCau() {
        val c = DichCaBai.gopCau(listOf(d(0.0, 1.0, "I met Mr."), d(1.0, 2.0, "Smith in the U.S."), d(2.0, 3.0, "and Dr."), d(3.0, 4.0, "Lee too."), d(4.0, 5.0, "Bye.")))
        assertEquals(listOf("I met Mr. Smith in the U.S. and Dr. Lee too.", "Bye."), c.map { it.goc })
    }

    @Test fun G3b_baChamLaChuaHetCau() {
        val c = DichCaBai.gopCau(listOf(d(0.0, 1.0, "So I thought..."), d(1.0, 2.0, "maybe not."), d(2.0, 3.0, "Right.")))
        assertEquals(listOf("So I thought... maybe not.", "Right."), c.map { it.goc })
    }

    @Test fun G4_tuDongKhongDauCau_ngatTheoLangVaDoDai() {
        // phụ đề tự động: không đoạn nào có dấu câu
        val ds = listOf(d(0.0, 1.5, "so today we are going"), d(1.5, 3.0, "to talk about money"), d(4.0, 5.0, "and why it matters"))
        val c = DichCaBai.gopCau(ds)
        assertEquals(listOf("so today we are going to talk about money", "and why it matters"), c.map { it.goc })   // lặng 1 giây → ngắt
        val dai = (0 until 12).map { d(it * 1.0, it + 1.0, "word word word") }                                     // 36 từ liền, không lặng
        val c2 = DichCaBai.gopCau(dai)
        assertTrue("câu tự động không quá 25 từ: ${c2.map { it.goc.split(' ').size }}", c2.all { it.goc.split(' ').size <= 25 })
        assertTrue(c2.all { it.kt - it.bd <= 8000 })
    }

    @Test fun G5_coDauCauNhungCauQuaDai_catOGioiHan() {
        val ds = (0 until 5).map { d(it * 1.0, it + 0.8, "This is fine.") } + (0 until 20).map { d(5.0 + it, 6.0 + it, "and then more words here") }
        val c = DichCaBai.gopCau(ds)
        assertEquals(5, c.count { it.goc == "This is fine." })
        assertTrue(c.drop(5).all { it.kt - it.bd <= 15000 && it.goc.split(' ').size <= 45 })
        assertEquals(ds.drop(5).joinToString(" ") { it.chu }, c.drop(5).joinToString(" ") { it.goc })   // không mất chữ nào
    }

    @Test fun G6_langLauLuonNgat() {
        val c = DichCaBai.gopCau(listOf(d(0.0, 1.0, "First part, and"), d(4.0, 5.0, "a new thought."), d(5.0, 6.0, "Okay."), d(6.0, 7.0, "Yes."), d(7.0, 8.0, "Fine."), d(8.0, 9.0, "Great.")))
        assertEquals("First part, and", c[0].goc)
    }

    @Test fun G7_tiengTrungNoiKhongDauCach() {
        val c = DichCaBai.gopCau(listOf(d(0.0, 1.0, "我们今天"), d(1.0, 2.0, "去学校。")), kyTu = true)
        assertEquals(listOf("我们今天去学校。"), c.map { it.goc })
    }

    @Test fun G8_soVaGioKhongLamNgat() {
        val c = DichCaBai.gopCau(listOf(d(0.0, 1.0, "It costs 3.5"), d(1.0, 2.0, "million at 10:30 today."), d(2.0, 3.0, "Wow."), d(3.0, 4.0, "Yes.")))
        assertEquals("It costs 3.5 million at 10:30 today.", c[0].goc)
    }

    @Test fun G9_rong() {
        assertTrue(DichCaBai.gopCau(emptyList()).isEmpty())
        assertTrue(DichCaBai.gopCau(listOf(d(0.0, 1.0, "[Music]"))).isEmpty())
    }

    // ---------- N: số tiếng tối đa theo thời lượng ----------
    @Test fun N1_N2_soTieng() {
        assertEquals(9, DichCaBai.soTiengToiDa(2000))
        assertEquals(3, DichCaBai.soTiengToiDa(200))
        assertEquals(7, DichCaBai.demTieng("Cảnh được ghép từ — các cú máy."))   // dấu gạch không tính là tiếng
        assertEquals(0, DichCaBai.demTieng(" … "))
    }

    // ---------- T: tên riêng, thuật ngữ ----------
    @Test fun T1_ungVienTenRieng() {
        val c = listOf("Today Steven Bartlett talks to Elon Musk.", "I think Steven Bartlett is right.", "So the CEO said OK.", "The CEO of Tesla.", "Okay, I'm here.")
            .mapIndexed { i, s -> DichCaBai.Cau(i * 1000L, i * 1000L + 900, s) }
        val u = DichCaBai.ungVienTen(c)
        assertTrue(u.toString(), "Steven Bartlett" in u)
        assertTrue(u.toString(), "CEO" in u)
        assertTrue(u.toString(), "Elon Musk" in u)        // cụm 2 chữ viết hoa: lấy dù chỉ 1 lần
        assertFalse(u.toString(), "I" in u || "I'm" in u || "OK" in u || "Okay" in u || "Today" in u || "So" in u || "The" in u)
    }

    // ---------- C: chia cụm ----------
    @Test fun C1_chiaCumKhongCatGiuaCau() {
        val c = (0 until 10).map { DichCaBai.Cau(it * 1000L, it * 1000L + 900, "x".repeat(100)) }
        val cum = DichCaBai.chiaCum(c, (0 until 10).toList(), 350)
        assertEquals(listOf(listOf(0, 1, 2), listOf(3, 4, 5), listOf(6, 7, 8), listOf(9)), cum)
        val dai = listOf(DichCaBai.Cau(0, 1, "y".repeat(900)), DichCaBai.Cau(1, 2, "z"))
        assertEquals(listOf(listOf(0), listOf(1)), DichCaBai.chiaCum(dai, listOf(0, 1), 350))
        assertEquals(listOf(listOf(0, 1), listOf(5)), DichCaBai.chiaCum(c, listOf(0, 1, 5), 350))   // câu không liền nhau → cụm khác
    }

    @Test fun C2_noiDungCumCoNguCanhThuatNguVaSoTieng() {
        val c = listOf(DichCaBai.Cau(0, 2000, "Sequences are made up of scenes."), DichCaBai.Cau(2000, 4000, "And scenes are made up of shots."), DichCaBai.Cau(4000, 6000, "Tesla grew."))
        val nd = DichCaBai.noiDungCum(c, listOf(1, 2), listOf("Sequences are made up of scenes." to "Phân đoạn được ghép từ các cảnh."),
            mapOf("shots" to "cú máy", "Netflix" to "Netflix"), "Tesla = Tesla\nrác")
        assertTrue(nd, nd.contains("shots = cú máy"))
        assertFalse("thuật ngữ không có trong cụm thì không gửi", nd.contains("Netflix"))
        assertTrue(nd.contains("Tesla = Tesla")); assertFalse(nd.contains("rác"))
        assertTrue(nd.contains("\"Sequences are made up of scenes.\" → \"Phân đoạn được ghép từ các cảnh.\""))
        assertTrue(nd, nd.contains("1. [≤9] And scenes are made up of shots.") && nd.contains("2. [≤9] Tesla grew."))
    }

    // ---------- Y: đọc câu trả lời của AI ----------
    @Test fun Y1_docJsonNhieuDang() {
        val a = DichCaBai.docCum("<think>…</think>```json\n{\"dich\":{\"1\":\"Một.\",\"2\":\"Hai.\"},\"thuat_ngu\":{\"shot\":\"cú máy\"}}\n```", 2)!!
        assertEquals(mapOf(1 to "Một.", 2 to "Hai."), a.dich); assertEquals("cú máy", a.thuatNgu["shot"])
        assertEquals(mapOf(1 to "Một.", 2 to "Hai."), DichCaBai.docCum("{\"1\":\"Một.\",\"2\":\"Hai.\"}", 2)!!.dich)
        assertEquals(mapOf(1 to "Một.", 2 to "Hai."), DichCaBai.docCum("{\"dich\":[\"Một.\",\"Hai.\"]}", 2)!!.dich)
    }

    @Test fun Y2_Y3_thieuThuaRongKhongLechCau() {
        val a = DichCaBai.docCum("{\"dich\":{\"1\":\"Một.\",\"3\":\"  \",\"7\":\"Bảy?\",\"x\":\"rác\"}}", 3)!!
        assertEquals(mapOf(1 to "Một."), a.dich)
    }

    @Test fun Y4_khongPhaiJson() {
        assertNull(DichCaBai.docCum("Xin lỗi, tôi không thể giúp.", 2))
        assertNull(DichCaBai.docCum("{\"dich\":{}}", 2))
        assertNull(DichCaBai.docCum("", 2))
    }

    private fun cauMau(n: Int) = (0 until n).map { DichCaBai.Cau(it * 2000L, it * 2000L + 1900, "Sentence $it.") }

    @Test fun C3_cauKeTiepChiDeHieuMach_nguCanhChuaDichChiCoCauGoc() {
        val c = cauMau(4)
        val nd = DichCaBai.noiDungCum(c, listOf(2), listOf("Sentence 0." to "", "Sentence 1." to "Câu 1."), emptyMap(), "", sau = listOf("Sentence 3."))
        assertTrue(nd, nd.contains("\"Sentence 0.\"\n") && nd.contains("\"Sentence 1.\" → \"Câu 1.\""))
        assertTrue(nd, nd.contains("Câu kế tiếp (chỉ để hiểu mạch, KHÔNG dịch):\n\"Sentence 3.\""))
        assertTrue(nd.indexOf("1. [≤9] Sentence 2.") < nd.indexOf("Câu kế tiếp"))
    }

    // ---------- L: lưu bản dịch ----------
    @Test fun L1_L2_L3_luuVaDocLai() {
        val f = File.createTempFile("dich", ".json"); f.delete()
        val c = cauMau(3); val bd = DichCaBai.BanDich(c)
        bd.dich[0] = "Câu 0."; bd.boDich[0] = "Gemini"; bd.thuatNgu.them(mapOf("shot" to "cú máy")); bd.xungHo = "tôi/anh"
        DichCaBai.ghi(f, bd)
        val lai = DichCaBai.doc(f, c)!!
        assertEquals("Câu 0.", lai.dich[0]); assertEquals("", lai.dich[1]); assertEquals("Gemini", lai.boDich[0])
        assertEquals("cú máy", lai.thuatNgu.ds()["shot"]); assertEquals("tôi/anh", lai.xungHo); assertEquals(1, lai.soDaDich)
        assertNull("câu gốc khác (cách gộp đổi) → không dùng bản cũ", DichCaBai.doc(f, cauMau(4)))
        assertEquals("đọc để hiện không cần phụ đề", "Câu 0.", DichCaBai.docTho(f)!!.dich[0])
        assertNull(DichCaBai.docTho(File(f.path + "khong-co")))
        f.writeText("{hỏng"); assertNull(DichCaBai.doc(f, c)); assertFalse("tệp hỏng bị xoá", f.exists())
    }

    @Test fun L5_tenTepTheoIdVaTieng() {
        assertEquals("abc_DEF-123_en_vi.json", DichCaBai.tenTep("abc_DEF-123", "en-US", "vi"))
        assertEquals("x_en_vi.json", DichCaBai.tenTep("x/../", "en", "vi"))
    }

    // ---------- Skill ----------
    @Test fun S1_skillDienDuChoTrong() {
        val s = DichCaBai.dienSkill(skill("dich_ca_bai.md"), "en", "vi", "phỏng vấn", "tôi/anh")
        assertFalse(Regex("\\{[A-Z_]+\\}").containsMatchIn(s)); assertFalse(s.startsWith("---"))
        assertTrue(s.contains("tiếng Anh") && s.contains("tiếng Việt") && s.contains("phỏng vấn") && s.contains("tôi/anh"))
        assertTrue(s.contains("\"dich\"") && s.contains("[≤"))
        val l = DichCaBai.dienSkill(skill("doc_luot.md"), "en", "vi", "", "")
        assertTrue(l.contains("thuat_ngu") && l.contains("xung_ho")); assertFalse(Regex("\\{[A-Z_]+\\}").containsMatchIn(l))
    }
}
