package com.dichsongngu.dich_song_ngu

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import java.io.File
import java.net.ServerSocket
import kotlin.concurrent.thread

class PhienDichTest {
    private val skill = File("../../assets/phien_dich_vien.md").let { if (it.exists()) it.readText() else File("assets/phien_dich_vien.md").readText() }

    @Test fun dienSkill_khongConChoTrong() {
        val s = PhienDich.dienSkill(skill, "en", "vi", "phim", "")
        assertTrue(s.contains("từ tiếng Anh sang tiếng Việt"))
        assertTrue(s.contains("Thể loại video: phim"))
        assertTrue(s.contains("vui, buon, hoi"))
        assertTrue("không còn {…}: ${Regex("\\{[A-Z_]+\\}").find(s)?.value}", !Regex("\\{[A-Z_]+\\}").containsMatchIn(s))
        assertTrue(!s.startsWith("---"))
        assertTrue(s.contains("ĐÚNG NGHĨA") && s.contains("con_lai"))
    }

    @Test fun noiDung_coNguCanhTuDienThuatNgu() {
        val nd = PhienDich.noiDung("hello there", listOf("Mom?" to "Mẹ ơi?"), mapOf("Nexora" to "Nexora"), "Iron Man = Người Sắt\nrác", het = true)
        assertTrue(nd.contains("\"Mom?\" → \"Mẹ ơi?\""))
        assertTrue(nd.contains("Từ điển riêng:\nIron Man = Người Sắt\n"))
        assertTrue(!nd.contains("rác"))
        assertTrue(nd.contains("Nexora = Nexora"))
        assertTrue(nd.contains("Hết đoạn: có"))
        assertTrue(nd.endsWith("Đoạn mới:\nhello there"))
    }

    @Test fun docKetQua_jsonVaKhongJson() {
        val k = PhienDich.docKetQua("```json\n{\"dich\":\"Chào.\",\"camxuc\":\"vui\",\"con_lai\":\"and the\",\"thuat_ngu\":{\"Tony\":\"Tony\"}}\n```")!!
        assertEquals("Chào.", k.dich); assertEquals(NguDieu.CamXuc.VUI, k.camXuc); assertEquals("and the", k.conLai); assertEquals("Tony", k.thuatNgu["Tony"])
        val t = PhienDich.docKetQua("<think>hmm</think>[buon] Tôi nhớ em.")!!
        assertEquals("Tôi nhớ em.", t.dich); assertEquals(NguDieu.CamXuc.BUON, t.camXuc); assertEquals("", t.conLai)
        assertNull(PhienDich.docKetQua("  "))
    }

    @Test fun tachCauTron_theoDauCau() {
        assertEquals("Hello there. How are you?" to "I was going", PhienDich.tachCauTron("Hello there. How are you? I was going"))
        assertEquals("" to "and then we", PhienDich.tachCauTron("and then we"))
        assertEquals("He said \"stop!\"" to "", PhienDich.tachCauTron("He said \"stop!\""))
        assertEquals("Version 2.5 is out." to "", PhienDich.tachCauTron("Version 2.5 is out."))   // dấu chấm trong số không cắt
    }

    /** AI giả làm đúng theo skill: dịch phần trọn ý, trả lại phần dở. */
    private fun aiGia(ghi: MutableList<String>): (String) -> String? = { nd ->
        ghi += nd
        val doan = nd.substringAfter("Đoạn mới:\n")
        when {
            doan == "we sat by the river bank all afternoon and the water was" ->
                """{"dich":"Chúng tôi ngồi bên bờ sông cả buổi chiều.","camxuc":"binhthuong","con_lai":"and the water was","thuat_ngu":{}}"""
            doan == "and the water was so clear that we could see the fish" ->
                """{"dich":"Nước trong đến mức nhìn thấy cả cá.","camxuc":"vui","con_lai":"","thuat_ngu":{"Mekong":"Mê Kông"}}"""
            nd.contains("Hết đoạn: có") -> """{"dich":"Rồi chúng tôi…","camxuc":"binhthuong","con_lai":"","thuat_ngu":{}}"""
            else -> """{"dich":"","camxuc":"binhthuong","con_lai":"$doan","thuat_ngu":{}}"""
        }
    }

    @Test fun thongDich_ghepCauDo_dichDu() {
        val ghi = mutableListOf<String>(); var gio = 0L
        val t = ThongDich("skill", "", coDauCau = false, goiAi = aiGia(ghi), duPhong = { null }, bayGio = { gio })
        val a = t.xuLy("we sat by the river bank all afternoon and the water was")!!
        assertEquals("Chúng tôi ngồi bên bờ sông cả buổi chiều.", a.dich)
        assertEquals("we sat by the river bank all afternoon", a.goc)            // dòng gốc chỉ hiện phần đã dịch
        assertEquals("and the water was", t.giu.conLai)
        gio = 2000
        val b = t.xuLy("so clear that we could see the fish")!!                  // câu dở được ghép với đoạn sau
        assertEquals("Nước trong đến mức nhìn thấy cả cá.", b.dich)
        assertTrue(ghi[1].endsWith("Đoạn mới:\nand the water was so clear that we could see the fish"))
        assertTrue("có ngữ cảnh câu trước", ghi[1].contains("bờ sông"))
        assertEquals("Mê Kông", t.thuatNgu.ds()["Mekong"])
        assertEquals("", t.giu.conLai)
    }

    @Test fun thongDich_cauDoChoLau_thiDichHet() {
        var gio = 0L
        val t = ThongDich("skill", "", false, aiGia(mutableListOf()), { null }, { gio })
        assertNull(t.xuLy("and then we"))
        assertEquals("and then we", t.giu.conLai)
        gio = 3000; assertTrue(!t.nenXa())
        gio = 6500; assertTrue(t.nenXa())
        assertEquals("Rồi chúng tôi…", t.xuLy("", het = true)!!.dich)
        assertEquals("", t.giu.conLai)
    }

    @Test fun thongDich_giuQuaDai_thiDichHet() {
        val ghi = mutableListOf<String>()
        val t = ThongDich("skill", "", false, aiGia(ghi), { null })
        t.xuLy("a ".repeat(150))
        assertTrue(!ghi[0].contains("Hết đoạn"))
        t.xuLy("b ".repeat(150))
        assertTrue("dài quá 400 ký tự thì bắt dịch hết", ghi[1].contains("Hết đoạn: có"))
        assertEquals("", t.giu.conLai)
    }

    @Test fun thongDich_aiLoi_duPhongChiDichCauTron() {
        val dp = mutableListOf<String>()
        val t = ThongDich("skill", "", coDauCau = true, goiAi = { null }, duPhong = { dp += it; "[dịch] $it" })
        val a = t.xuLy("Hello there. How are you? I was going")!!
        assertEquals(listOf("Hello there. How are you?"), dp)
        assertEquals("duPhong", a.boDich)
        assertEquals("I was going", t.giu.conLai)
    }

    @Test fun thongDich_nguonKhongDauCau_dichCaDoan() {                               // 1.7.8 lỗi 3: nghe trên máy (Vosk)
        val dp = mutableListOf<String>()
        val t = ThongDich("skill", "", coDauCau = true, goiAi = null, duPhong = { dp += it; "[dịch] $it" })
        val a = t.xuLy("xin chao cac ban hom nay", dauCau = false)!!
        assertEquals(listOf("xin chao cac ban hom nay"), dp)
        assertEquals("xin chao cac ban hom nay", a.goc)
        assertEquals("", t.giu.conLai)
        assertNull(t.xuLy("chung ta noi ve"))                                        // mặc định vẫn theo coDauCau (chờ dấu câu)
        assertEquals("chung ta noi ve", t.giu.conLai)
    }

    @Test fun thongDich_aiTraConLaiSai_khongMatChu() {
        val t = ThongDich("skill", "", false, { """{"dich":"Xin chào.","camxuc":"vui","con_lai":"chữ không có trong đoạn","thuat_ngu":{}}""" }, { null })
        t.xuLy("hello")
        assertEquals("", t.giu.conLai)        // con_lai bịa ra thì bỏ qua, không ghép rác vào lần sau
    }

    private fun khung(bien: Int, n: Int = 1600) = ShortArray(n) { if (it % 20 < 10) bien.toShort() else (-bien).toShort() }

    @Test fun catDoan_choNgungMoiCat() {
        val c = NgheWhisper.CatDoan()
        val noi = khung(3000); val im = ShortArray(1600)
        repeat(5) { assertNull(c.them(im, 1600)) }                       // im lặng trước khi nói: bỏ
        repeat(20) { assertNull(c.them(noi, 1600)) }                     // nói 2 giây
        repeat(6) { assertNull(c.them(im, 1600)) }                       // ngừng 0,6 giây: chưa cắt
        val d = c.them(im, 1600)                                         // 0,7 giây: cắt
        assertTrue(d != null && d.size == 27 * 1600)
    }

    @Test fun catDoan_nhacNen_vanNhanRaChoNgung() {
        // Video có nhạc nền to (biên độ 1500 > ngưỡng cũ) + lời nói (6000), ngừng nói 0,4 giây sau mỗi 3 giây
        val c = NgheWhisper.CatDoan()
        val nhac = khung(1500); val noi = khung(6000)
        repeat(30) { c.them(nhac, 1600) }                                // 3 giây chỉ có nhạc: app học mức nền
        var catLuc = -1; var dem = 0
        loop@ for (lan in 0 until 5) {
            repeat(30) { dem++; if (c.them(noi, 1600) != null && catLuc < 0) catLuc = dem }
            repeat(4) { dem++; if (c.them(nhac, 1600) != null && catLuc < 0) catLuc = dem }
            if (catLuc > 0) break@loop
        }
        assertTrue("phải cắt ở chỗ ngừng sau ~6 giây, không chờ 12–15 giây (cắt ở khung $catLuc)", catLuc in 60..72)
        assertEquals(0, c.soLanCatCung)
    }

    @Test fun catDoan_noiLienKhongNgung_catChoNhoNhat_giuPhanSau() {
        val c = NgheWhisper.CatDoan()
        val noi = khung(4000); val giuaTu = khung(1200); val laySuc = khung(500)
        var d: ShortArray? = null; var i = 0
        // nói liền: cứ 3 khung có 1 khung nghỉ giữa từ (0,1 giây, không phải chỗ ngừng); khung 100 là chỗ lấy hơi
        while (d == null && i < 200) { i++; d = c.them(if (i == 100) laySuc else if (i % 3 == 0) giuaTu else noi, 1600) }
        assertEquals("cắt ở 12 giây", 120, i)
        assertEquals("cắt đúng sau khung nhỏ nhất", 100 * 1600, d!!.size)
        assertEquals(1, c.soLanCatCung)
        val tiep = c.xa()!!
        assertEquals("phần sau chỗ cắt được giữ cho đoạn kế", 20 * 1600, tiep.size)
    }

    @Test fun yeuCauWhisper_multipart() {
        val (url, dau, than) = NgheWhisper.yeuCau("gsk", "", "en", "Previous sentence.", ShortArray(16000))
        assertEquals(NgheWhisper.URL_GROQ, url)
        assertEquals("Bearer gsk", dau["Authorization"])
        val s = String(than, Charsets.ISO_8859_1)
        assertTrue(s.contains("name=\"model\"\r\n\r\nwhisper-large-v3-turbo"))
        assertTrue(s.contains("name=\"language\"\r\n\r\nen"))
        assertTrue(s.contains("name=\"prompt\"\r\n\r\nPrevious sentence."))
        assertTrue(s.contains("filename=\"doan.wav\"") && s.contains("RIFF"))
        assertTrue(NgheWhisper.laCauBia(" Thank you for watching!") && !NgheWhisper.laCauBia("I watched it."))
    }

    /** Máy chủ giả: trả lần lượt các câu trả lời, ghi lại yêu cầu nhận được (đọc theo byte). */
    private fun mayChu(traLoi: List<Pair<Int, String>>, nhan: MutableList<ByteArray>, dauThem: Map<Int, String> = emptyMap()): Int {
        val ss = ServerSocket(0)
        thread(isDaemon = true) {
            for ((lan, cap) in traLoi.withIndex()) { val (ma, than) = cap
                val sk = ss.accept(); val vao = sk.getInputStream()
                fun dong(): String { val o = java.io.ByteArrayOutputStream(); while (true) { val c = vao.read(); if (c < 0 || c == '\n'.code) break; if (c != '\r'.code) o.write(c) }; return o.toString("UTF-8") }
                var dai = 0; val dau = StringBuilder()
                while (true) { val d = dong(); if (d.isEmpty()) break; dau.append(d).append('\n'); if (d.startsWith("Content-Length:", true)) dai = d.substringAfter(':').trim().toInt() }
                val buf = ByteArray(dai); var da = 0; while (da < dai) { val n = vao.read(buf, da, dai - da); if (n < 0) break; da += n }
                synchronized(nhan) { nhan += dau.toString().toByteArray() + buf }
                val b = than.toByteArray()
                sk.getOutputStream().apply { write("HTTP/1.1 $ma X\r\nContent-Type: application/json\r\nContent-Length: ${b.size}\r\n${dauThem[lan] ?: ""}Connection: close\r\n\r\n".toByteArray()); write(b); flush() }
                sk.close()
            }
            ss.close()
        }
        return ss.localPort
    }

    @Test fun whisper_goiThat_mayChuGia() {
        val nhan = mutableListOf<ByteArray>()
        val cong = mayChu(listOf(200 to """{"text":" We sat by the river bank. "}""", 401 to """{"error":{"message":"Invalid API Key"}}""", 429 to """{"error":{"message":"Rate limit reached for ASH"}}"""), nhan)
        val url = "http://127.0.0.1:$cong/openai/v1/audio/transcriptions"
        assertEquals("We sat by the river bank.", NgheWhisper.nghe("gsk_a", "en", "", ShortArray(32000), url = url))
        val loi = arrayOf("")
        assertNull(NgheWhisper.nghe("gsk_sai", "en", "", ShortArray(16000), loi, url = url))
        assertTrue(loi[0].startsWith("Khoá sai"))
        val ma = intArrayOf(0)
        assertNull(NgheWhisper.nghe("gsk_a", "en", "", ShortArray(16000), loi, url = url, maLoi = ma))
        assertEquals(429, ma[0])
        val yc = String(nhan[0], Charsets.ISO_8859_1)
        assertTrue(yc.contains("Authorization: Bearer gsk_a") && yc.contains("multipart/form-data; boundary="))
        assertTrue("gửi đủ 2 giây tiếng (64000 byte + đầu WAV)", nhan[0].size > 64000)
        assertNull(NgheWhisper.nghe("", "en", "", ShortArray(10)))
    }

    @Test fun aiGoiTho_traNguyenVan_vaChayQuaThongDich() {
        val nhan = mutableListOf<ByteArray>()
        val json = """{\"dich\":\"Chúng tôi ngồi bên bờ sông.\",\"camxuc\":\"binhthuong\",\"con_lai\":\"and the\",\"thuat_ngu\":{}}"""
        val cong = mayChu(listOf(200 to """{"choices":[{"message":{"content":"$json"}}]}"""), nhan)
        val ch = AiDich.CauHinh("openai", "http://127.0.0.1:$cong/v1/chat/completions", "k", "openai/gpt-oss-120b")
        val he = PhienDich.dienSkill(skill, "en", "vi", "", "")
        val t = ThongDich(he, "", false, goiAi = { nd -> AiDich.goiTho(ch, he, nd) }, duPhong = { null })
        val h = t.xuLy("we sat by the river bank and the")!!
        assertEquals("Chúng tôi ngồi bên bờ sông.", h.dich)
        assertEquals("and the", t.giu.conLai)
        val yc = String(nhan[0], Charsets.UTF_8)
        assertTrue("skill được gửi làm hướng dẫn", yc.contains("ĐÚNG NGHĨA"))
        assertTrue(yc.contains("\"reasoning_effort\":\"low\"") || !yc.contains("reasoning_effort"))
    }

    @Test fun hanMucAi_docThoiGian_vaChoKhiSapHet() {
        assertEquals(7660L, AiDich.HanMucAi.thoiGian("7.66s"))
        assertEquals(179560L, AiDich.HanMucAi.thoiGian("2m59.56s"))
        assertEquals(120L, AiDich.HanMucAi.thoiGian("120ms"))
        assertNull(AiDich.HanMucAi.thoiGian("abc"))
        val h = AiDich.HanMucAi()
        assertEquals(0L, h.cho(0))
        h.capNhat(mapOf("x-ratelimit-remaining-tokens" to "5000", "x-ratelimit-reset-tokens" to "4.5s"), 1000)
        h.ghiToken(900)
        assertEquals("còn đủ token thì gọi ngay", 0L, h.cho(1000))
        h.capNhat(mapOf("x-ratelimit-remaining-tokens" to "400", "x-ratelimit-reset-tokens" to "3s"), 2000)
        assertEquals("sắp hết thì chờ tới lúc hồi", 2500L, h.cho(2500))
        assertEquals(2000L, h.choSau429(mapOf("retry-after" to "2"), ""))
        assertEquals(7500L, h.choSau429(emptyMap(), """{"error":{"message":"Rate limit reached ... Please try again in 7.5s. Need more tokens?"}}"""))
    }

    @Test fun goiTho_bi429_choRoiThuLai_khongPhaiDungGoogle() {
        val nhan = mutableListOf<ByteArray>()
        val cong = mayChu(listOf(429 to """{"error":{"message":"Rate limit reached for model openai/gpt-oss-120b. Please try again in 1.2s."}}""",
            200 to """{"choices":[{"message":{"content":"{\"dich\":\"Xin chào.\",\"con_lai\":\"\"}"}}],"usage":{"prompt_tokens":1700,"completion_tokens":40,"prompt_tokens_details":{"cached_tokens":1536}}}"""),
            nhan, mapOf(0 to "retry-after: 1\r\n", 1 to "x-ratelimit-remaining-tokens: 6500\r\nx-ratelimit-reset-tokens: 9s\r\n"))
        val ch = AiDich.CauHinh("openai", "http://127.0.0.1:$cong/v1/chat/completions", "k", "openai/gpt-oss-120b")
        val t0 = System.currentTimeMillis()
        val r = AiDich.goiTho(ch, "skill", "Đoạn mới:\nhello")
        assertTrue("chờ khoảng 1 giây theo retry-after", System.currentTimeMillis() - t0 >= 900)
        assertTrue(r!!.contains("Xin chào."))
        assertEquals(2, nhan.size)
        assertEquals(6500, AiDich.hanMuc.conToken)
        assertEquals(1700 - 1536 + 40, AiDich.hanMuc.tokenLanTruoc)
    }
}
