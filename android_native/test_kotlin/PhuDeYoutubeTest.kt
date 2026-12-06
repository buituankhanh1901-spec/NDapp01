package com.dichsongngu.dich_song_ngu

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import java.io.File
import java.nio.file.Files

/** Kiểm các lỗi dự kiến ghi ở đầu PhuDeYoutube.kt. Mẫu trả về thật của YouTube lấy từ youtube-transcript-api (MIT). */
class PhuDeYoutubeTest {
    private fun mau(ten: String) = javaClass.getResource("/youtube/$ten")!!.readText()
    private val id = "GJLlxj_dtq8"

    // ---------- K: link ----------
    @Test fun K1_youtuBe_coSi() = assertEquals(id, PhuDeYoutube.layId("https://youtu.be/$id?si=AbCdEf123"))
    @Test fun K2_watch_vKhongDungDau() = assertEquals(id, PhuDeYoutube.layId("https://www.youtube.com/watch?feature=share&v=$id&t=42s"))
    @Test fun K3_mobile_music() {
        assertEquals(id, PhuDeYoutube.layId("https://m.youtube.com/watch?v=$id"))
        assertEquals(id, PhuDeYoutube.layId("https://music.youtube.com/watch?v=$id&list=RD"))
    }
    @Test fun K4_shorts_live_embed() {
        assertEquals(id, PhuDeYoutube.layId("https://youtube.com/shorts/$id?feature=share"))
        assertEquals(id, PhuDeYoutube.layId("https://www.youtube.com/live/$id"))
        assertEquals(id, PhuDeYoutube.layId("https://www.youtube-nocookie.com/embed/$id"))
    }
    @Test fun K5_chiaSeKemChu() = assertEquals(id, PhuDeYoutube.layId("Xem cái này nè: How to learn fast\nhttps://youtu.be/$id"))
    @Test fun K6_khongPhaiYoutube() {
        assertNull(PhuDeYoutube.layId("https://vimeo.com/123456789"))
        assertNull(PhuDeYoutube.layId("xin chào"))
        assertNull(PhuDeYoutube.layId(""))
    }
    @Test fun K7_dungIdVaSaiDoDai() {
        assertEquals(id, PhuDeYoutube.layId("  $id "))
        assertNull(PhuDeYoutube.layId("https://youtu.be/abc"))
        assertNull(PhuDeYoutube.layId("GJLlxj_dtq"))
    }

    // ---------- Y: trang và câu trả lời ----------
    @Test fun Y1_trangDongY() {
        val h = mau("youtube_consent_page.html")
        assertTrue(PhuDeYoutube.laTrangDongY(h))
        assertEquals("cb.20210328-17-p0.de+FX+119", PhuDeYoutube.giaTriDongY(h))
        assertFalse(PhuDeYoutube.laTrangDongY(mau("youtube.html")))
    }
    @Test fun Y2_layKhoa_vaKhongThay() {
        assertEquals("AIzaSyAO_FJ2SlqU8Q4STEHLGCilw_Y9_11qcW8", PhuDeYoutube.layKhoa(mau("youtube.html")))
        assertNull(PhuDeYoutube.layKhoa("<html></html>"))
    }
    @Test fun Y3_captcha_vaNotABot() {
        assertTrue(PhuDeYoutube.laCaptcha(mau("youtube_too_many_requests.html")))
        assertEquals("biChan", PhuDeYoutube.docDanhSach(mau("youtube_request_blocked.innertube.json")).second?.first)
    }
    @Test fun Y4_gioiHanTuoi() = assertEquals("canDangNhap", PhuDeYoutube.docDanhSach(mau("youtube_age_restricted.innertube.json")).second?.first)
    @Test fun Y5_khongXemDuoc_kemLyDo() {
        val (_, l) = PhuDeYoutube.docDanhSach(mau("youtube_video_unavailable.innertube.json"))
        assertEquals("khongXemDuoc", l?.first); assertEquals("This video is unavailable", l?.second)
        assertEquals("khongXemDuoc", PhuDeYoutube.docDanhSach(mau("youtube_unplayable.innertube.json")).second?.first)
    }
    @Test fun Y6_khongCoPhuDe() {
        assertEquals("khongCoPhuDe", PhuDeYoutube.docDanhSach(mau("youtube_transcripts_disabled.innertube.json")).second?.first)
        assertEquals("khongCoPhuDe", PhuDeYoutube.docDanhSach(mau("youtube_transcripts_disabled2.innertube.json")).second?.first)
        assertEquals("khongCoPhuDe", PhuDeYoutube.docDanhSach("""{"captions":{"playerCaptionsTracklistRenderer":{"captionTracks":[]}}}""").second?.first)
    }
    @Test fun Y7_canPoToken() {
        val (ds, l) = PhuDeYoutube.docDanhSach(mau("youtube_po_token_required.innertube.json"))
        assertNull(l)
        assertTrue(PhuDeYoutube.canPoToken(PhuDeYoutube.chonRanh(ds, "en")!!))
    }
    @Test fun Y8_saiDang() {
        assertEquals("khongDocDuoc", PhuDeYoutube.docDanhSach("<html>lỗi</html>").second?.first)
        assertEquals("khongDocDuoc", PhuDeYoutube.docDanhSach("").second?.first)
    }

    // ---------- danh sách thật ----------
    @Test fun danhSachThat_boFmtSrv3_coTenTieng() {
        val (ds, l) = PhuDeYoutube.docDanhSach(mau("youtube.innertube.json"))
        assertNull(l); assertTrue(ds.size > 5)
        assertTrue(ds.none { it.url.contains("fmt=srv3") })                                 // P1
        assertTrue(ds.all { it.ten.isNotEmpty() && it.ma.isNotEmpty() })
    }

    // ---------- C: chọn phụ đề ----------
    private fun r(ma: String, tuDong: Boolean) = PhuDeYoutube.Ranh(ma, ma, tuDong, "u/$ma/$tuDong")
    @Test fun C1_uuTienNguoiLam_roiTuDong_roiTiengKhac() {
        assertEquals(r("en", false), PhuDeYoutube.chonRanh(listOf(r("en", true), r("fr", false), r("en", false)), "en"))
        assertEquals(r("en", true), PhuDeYoutube.chonRanh(listOf(r("fr", false), r("en", true)), "en"))
        assertEquals(r("fr", false), PhuDeYoutube.chonRanh(listOf(r("de", true), r("fr", false)), "en"))
        assertEquals(r("de", true), PhuDeYoutube.chonRanh(listOf(r("de", true)), "en"))
        assertNull(PhuDeYoutube.chonRanh(emptyList(), "en"))
    }
    @Test fun C2_maVung() = assertEquals(r("en-GB", false), PhuDeYoutube.chonRanh(listOf(r("vi", false), r("en-GB", false)), "en"))
    @Test fun C_danhSachThatNlEn() {
        val (ds, _) = PhuDeYoutube.docDanhSach(mau("youtube_ww1_nl_en.innertube.json"))
        val c = PhuDeYoutube.chonRanh(ds, "en")!!
        assertTrue(c.ma.startsWith("en"))
    }

    // ---------- P: đọc XML ----------
    @Test fun P_xmlThat() {
        val d = PhuDeYoutube.docXml(mau("transcript.xml"))
        assertEquals(3, d.size)                                                              // P3 bỏ đoạn rỗng
        assertEquals("this is not the original transcript", d[1].chu)                       // P2 bỏ thẻ <i>
        assertEquals(1540L, d[1].bdMs)
        assertEquals(5700L, d[1].ktMs)                                                       // 1,54 + 4,16 = 5,70
    }
    @Test fun P2_maHoaHaiLan_vaFont() {
        val x = """<transcript><text start="1" dur="2">I&amp;#39;m &lt;font color=&quot;#E5E5E5&quot;&gt;here&lt;/font&gt; &amp;amp; now</text></transcript>"""
        assertEquals("I'm here & now", PhuDeYoutube.docXml(x)[0].chu)
    }
    @Test fun P4_chongGio_catTaiDauDoanSau() {
        val x = """<transcript><text start="0.0" dur="5.0">a</text><text start="2.0" dur="4.0">b</text></transcript>"""
        val d = PhuDeYoutube.docXml(x)
        assertEquals(2000L, d[0].ktMs); assertEquals(6000L, d[1].ktMs)
    }
    @Test fun P5_doiThuTu_thieuDur_theTuDong() {
        val x = """<transcript><text dur="1.5" start="3">x</text><text start="7">y</text><text start="9" dur="1"/></transcript>"""
        val d = PhuDeYoutube.docXml(x)
        assertEquals(2, d.size); assertEquals(3000L, d[0].bdMs); assertEquals(4500L, d[0].ktMs); assertEquals(7000L, d[1].ktMs)
    }
    @Test fun P6_xuongDong() {
        val x = "<transcript><text start=\"0\" dur=\"1\">hello\nworld  again</text></transcript>"
        assertEquals("hello world again", PhuDeYoutube.docXml(x)[0].chu)
    }
    @Test fun P_rong() = assertTrue(PhuDeYoutube.docXml("").isEmpty())

    // ---------- B: bộ nhớ đệm ----------
    @Test fun B1_ghiRoiDoc() {
        val dir = Files.createTempDirectory("yt").toFile()
        val ranh = PhuDeYoutube.Ranh("en", "English", true, "u")
        val kq = PhuDeYoutube.KetQua(id, ranh, listOf(ranh), listOf(PhuDeYoutube.Doan(0, 1000, "xin \"chào\""), PhuDeYoutube.Doan(1000, 2500, "b")))
        val f = PhuDeYoutube.tepDem(dir, id, "en")
        PhuDeYoutube.ghiDem(f, kq)
        val doc = PhuDeYoutube.docDem(f, id)
        assertNotNull(doc); assertTrue(doc!!.tuBoNho); assertEquals(kq.doan, doc.doan); assertTrue(doc.ranh!!.tuDong)
        // lay() dùng bộ nhớ đệm, không gọi mạng
        val lai = PhuDeYoutube.lay("https://youtu.be/$id", "en", dir)
        assertTrue(lai.tuBoNho); assertEquals("", lai.loi)
    }
    @Test fun B2_hongThiXoa() {
        val dir = Files.createTempDirectory("yt").toFile()
        val f = File(dir, "yt_${id}_en.json"); f.writeText("{hỏng")
        assertNull(PhuDeYoutube.docDem(f, id)); assertFalse(f.exists())
    }
    @Test fun B_tenTepAnToan() = assertEquals("yt_${id}_en-US.json", PhuDeYoutube.tepDem(File("/x"), id, "en-US/../").name)

    @Test fun linkSai_khongGoiMang() = assertEquals("khongPhaiLink", PhuDeYoutube.lay("https://vimeo.com/1", "en", null).loi)

    @Test fun goiChoGiaoDien_duTruong() {
        val ranh = PhuDeYoutube.Ranh("en", "English", false, "u")
        val m = PhuDeYoutube.choGiaoDien(PhuDeYoutube.KetQua(id, ranh, listOf(ranh), listOf(PhuDeYoutube.Doan(5, 9, "a"))))
        assertEquals(listOf(5L), m["bd"]); assertEquals(listOf("a"), m["chu"]); assertEquals(listOf("en"), m["cacRanh"])
    }

    // ---------- R: thêm sau khi các AI soát ----------
    @Test fun R3_baseUrlKhongPhaiHttp_boQua() {
        val j = """{"captions":{"playerCaptionsTracklistRenderer":{"captionTracks":[{"baseUrl":"&fmt=srv3","languageCode":"en"},{"baseUrl":"https://x/t?lang=fr&fmt=srv3","languageCode":"fr","name":{"simpleText":"French"}}]}}}"""
        val (ds, l) = PhuDeYoutube.docDanhSach(j)
        assertNull(l); assertEquals(1, ds.size); assertEquals("https://x/t?lang=fr", ds[0].url); assertEquals("French", ds[0].ten)
    }
    @Test fun R4_maQuaGioiHan_khongVangApp() {
        assertEquals("a&#2000000;b &#9999999999; c", PhuDeYoutube.giaiMa("a&#2000000;b &#9999999999; c"))
        assertEquals("a&#x110000;", PhuDeYoutube.giaiMa("a&#x110000;"))
        assertEquals("é😀", PhuDeYoutube.giaiMa("&#233;&#x1F600;"))
    }
    @Test fun R5_danhSachPhat() {
        assertTrue(PhuDeYoutube.laDanhSachPhat("https://www.youtube.com/playlist?list=PLabc123"))
        assertFalse(PhuDeYoutube.laDanhSachPhat("https://www.youtube.com/watch?v=$id&list=PLabc"))   // có video → lấy video
        assertEquals(id, PhuDeYoutube.layId("https://www.youtube.com/watch?list=PLabc&index=3&v=$id"))
        assertEquals("laDanhSachPhat", PhuDeYoutube.lay("https://youtube.com/playlist?list=PLx", "en", null).loi)
    }
    @Test fun R6_boNhoDem_theoTiengDaChon() {
        val dir = Files.createTempDirectory("yt").toFile()
        val ranh = PhuDeYoutube.Ranh("fr", "French", false, "u")
        PhuDeYoutube.ghiDem(PhuDeYoutube.tepDem(dir, id, "en"), PhuDeYoutube.KetQua(id, ranh, listOf(ranh), listOf(PhuDeYoutube.Doan(0, 1, "bonjour"))))
        val lai = PhuDeYoutube.lay(id, "en", dir)
        assertTrue(lai.tuBoNho); assertEquals("fr", lai.ranh!!.ma)                                  // chọn en mà video chỉ có fr → vẫn nhớ
        assertNull(PhuDeYoutube.docDem(PhuDeYoutube.tepDem(dir, id, "ja"), id))                     // chọn tiếng khác → không lấy nhầm
    }
    @Test fun R7_ytInitialPlayerResponse_trongTrang() {
        val json = mau("youtube.innertube.json")
        val html = "<script>var x={a:1};var ytInitialPlayerResponse = $json;var meta = document.createElement('meta');</script>"
        val cat = PhuDeYoutube.layPlayerTrongTrang(html)
        assertEquals(json, cat)
        assertNull(PhuDeYoutube.docDanhSach(cat!!).second)
        // ngoặc nằm trong chuỗi, có dấu \" thoát
        assertEquals("""{"a":"}{\"}","b":{"c":1}}""", PhuDeYoutube.layPlayerTrongTrang("""ytInitialPlayerResponse = {"a":"}{\"}","b":{"c":1}};x"""))
        assertNull(PhuDeYoutube.layPlayerTrongTrang("<html>không có</html>"))
        assertNull(PhuDeYoutube.layPlayerTrongTrang("ytInitialPlayerResponse = {\"a\":1"))       // bị cắt cụt
    }
    @Test fun R_doanRongXenGiua_khongNuotDoanSau() {
        val x = """<transcript><text start="1" dur="1">a</text><text start="2" dur="1"></text><text start="3" dur="1">b</text></transcript>"""
        assertEquals(listOf("a", "b"), PhuDeYoutube.docXml(x).map { it.chu })
    }
}
