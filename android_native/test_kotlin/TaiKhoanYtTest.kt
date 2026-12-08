package com.dichsongngu.dich_song_ngu

import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

class TaiKhoanYtTest {
    private val banh = "PREF=a; SAPISID=abc123/XYZ; SID=s"

    @After fun don() { TaiKhoanYt.luon = false; TaiKhoanYt.thu = false }

    @Test fun docSapisid() {
        assertEquals("abc123/XYZ", TaiKhoanYt.sapisid(banh))
        assertEquals("q", TaiKhoanYt.sapisid("__Secure-3PAPISID=q"))
        assertEquals(null, TaiKhoanYt.sapisid("PREF=a"))   // TK1
        assertEquals(null, TaiKhoanYt.sapisid(null))
    }

    @Test fun dauHashDungCongThuc() {
        // sha1("1700000000 abc https://www.youtube.com")
        val d = TaiKhoanYt.dauHash("abc", 1700000000)
        val h = java.security.MessageDigest.getInstance("SHA-1").digest("1700000000 abc https://www.youtube.com".toByteArray()).joinToString("") { "%02x".format(it) }
        assertEquals("SAPISIDHASH 1700000000_$h", d)
    }

    @Test fun khiBiChanKhongGuiNeuChuaThu() {                                        // TK2
        assertTrue(TaiKhoanYt.dauThem("https://www.youtube.com/youtubei/v1/player", banh).isEmpty())
        TaiKhoanYt.thu = true
        val d = TaiKhoanYt.dauThem("https://www.youtube.com/youtubei/v1/player", banh)
        assertEquals(banh, d["Cookie"]); assertTrue(d["Authorization"]!!.startsWith("SAPISIDHASH "))
    }

    @Test fun chiGuiChoMayChuDung() {                                                 // TK3
        TaiKhoanYt.luon = true
        assertTrue(TaiKhoanYt.dauThem("https://rr1---sn-x.googlevideo.com/videoplayback", banh).isEmpty())
        assertTrue(TaiKhoanYt.dauThem("https://i.ytimg.com/vi/a/hq.jpg", banh).isEmpty())
        assertTrue(TaiKhoanYt.dauThem("http://www.youtube.com/watch", banh).isEmpty())
        assertTrue(TaiKhoanYt.dauThem("https://www.youtube.com.evil.com/youtubei/v1/x", banh).isEmpty())
        val trang = TaiKhoanYt.dauThem("https://www.youtube.com/watch?v=a", banh)
        assertEquals(banh, trang["Cookie"]); assertEquals(null, trang["Authorization"])   // không phải /youtubei/ → không cần dấu
    }

    @Test fun docTaiKhoan() {
        val j = """{"actions":[{"getMultiPageMenuAction":{"menu":{"multiPageMenuRenderer":{"sections":[{"accountSectionListRenderer":{"contents":[{"accountItemSectionRenderer":{"contents":[{"accountItem":{"accountName":{"simpleText":"Khánh phụ"},"accountByline":{"simpleText":"khanhphu.app@gmail.com"}}}]}}]}}]}}}}]}"""
        assertEquals("Khánh phụ" to "khanhphu.app@gmail.com", TaiKhoanYt.docTaiKhoan(j))
        assertEquals("" to "", TaiKhoanYt.docTaiKhoan("không phải json"))            // TK6
    }

    @Test fun docKenh() {
        val j = """{"contents":{"x":[{"channelRenderer":{"channelId":"UCabc","title":{"simpleText":"Kênh A"},"thumbnail":{"thumbnails":[{"url":"//yt3.ggpht.com/a"}]}}},
            {"gridChannelRenderer":{"channelId":"UCdef","title":{"runs":[{"text":"Kênh "},{"text":"B"}]}}},
            {"channelRenderer":{"channelId":"UCabc","title":{"simpleText":"trùng"}}},
            {"channelRenderer":{"channelId":"khong-hop-le"}}]}}"""
        val ds = TaiKhoanYt.docKenh(j)
        assertEquals(listOf("UCabc", "UCdef"), ds.map { it.id })
        assertEquals("Kênh B", ds[1].ten)
        assertEquals("https://yt3.ggpht.com/a", ds[0].anh)
        assertTrue(TaiKhoanYt.docKenh("{").isEmpty())
    }
}
