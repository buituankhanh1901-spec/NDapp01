package com.dichsongngu.dich_song_ngu

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class HlsLiveTest {
    private val master = """#EXTM3U
#EXT-X-STREAM-INF:BANDWIDTH=2500000,CODECS="avc1.4d401f,mp4a.40.2",RESOLUTION=1280x720
https://manifest.googlevideo.com/api/hls_playlist/itag/95/index.m3u8
#EXT-X-STREAM-INF:BANDWIDTH=290000,CODECS="avc1.42c00b,mp4a.40.5",RESOLUTION=256x144
https://manifest.googlevideo.com/api/hls_playlist/itag/91/index.m3u8
#EXT-X-STREAM-INF:BANDWIDTH=150000,CODECS="avc1.42c00b",RESOLUTION=256x144
/chi/hinh.m3u8
"""

    @Test fun chonMucNheNhatCoTieng() {                                               // HL1
        assertEquals("https://manifest.googlevideo.com/api/hls_playlist/itag/91/index.m3u8", HlsLive.chonDanhSach(master, "https://a.b/master.m3u8"))
        val coAudio = "#EXTM3U\n#EXT-X-MEDIA:TYPE=AUDIO,GROUP-ID=\"a\",URI=\"tieng/ds.m3u8\"\n#EXT-X-STREAM-INF:BANDWIDTH=1\nhinh.m3u8\n"
        assertEquals("https://x.y/live/tieng/ds.m3u8", HlsLive.chonDanhSach(coAudio, "https://x.y/live/master.m3u8"))
        assertEquals("https://x.y/ds.m3u8", HlsLive.chonDanhSach("#EXTM3U\n#EXTINF:5,\na.ts\n", "https://x.y/ds.m3u8"))   // không phải master
    }

    private val ds = """#EXTM3U
#EXT-X-TARGETDURATION:5
#EXT-X-MEDIA-SEQUENCE:1200
#EXT-X-PROGRAM-DATE-TIME:2026-12-10T14:00:00.000+00:00
#EXTINF:5.0,
sq/1200/a.ts
#EXTINF:5.0,
https://cdn.x/sq/1201.ts
#EXT-X-PROGRAM-DATE-TIME:2026-12-10T14:00:10.000Z
#EXTINF:5.0,
/sq/1202.ts
#EXTINF:5.0,
sq/1203.ts
"""

    @Test fun docDanhSachDuGioVaDuongDan() {                                          // HL2, HL3
        val d = HlsLive.docDanhSach(ds, "https://m.g.com/live/ds.m3u8")
        assertEquals(listOf(1200L, 1201L, 1202L, 1203L), d.map { it.seq })
        assertEquals("https://m.g.com/live/sq/1200/a.ts", d[0].url)
        assertEquals("https://cdn.x/sq/1201.ts", d[1].url)
        assertEquals("https://m.g.com/sq/1202.ts", d[2].url)
        val t0 = HlsLive.gio("2026-12-10T14:00:00Z")!!
        assertEquals(listOf(t0, t0 + 5000, t0 + 10000, t0 + 15000), d.map { it.gioMs })
        assertTrue(!HlsLive.ketThuc(ds)); assertTrue(HlsLive.ketThuc(ds + "#EXT-X-ENDLIST\n"))
    }

    @Test fun batDauLuiDuGiay() {                                                      // HL4
        val d = (0 until 20).map { HlsLive.Doan(it.toLong(), 2.0, "u$it", null) }
        assertEquals(4, HlsLive.viTriBatDau(d))                 // 16 đoạn × 2 giây = 32 giây
        assertEquals(0, HlsLive.viTriBatDau(d.take(5)))         // ít hơn 32 giây → lấy hết
        assertEquals(listOf(18L, 19L), HlsLive.doanMoi(d, 17).map { it.seq })
    }

    @Test fun dongHoNeoTheoGioDoan() {                                                  // HL5
        val dh = HlsLive.DongHo()
        dh.vaoDoan(HlsLive.Doan(10, 2.0, "", 1_000_000)); dh.them(32_000)               // 2 giây
        assertEquals(1_002_000, dh.bayGio())
        dh.vaoDoan(HlsLive.Doan(11, 2.0, "", 1_002_000)); dh.them(16_000)
        assertEquals(1_003_000, dh.bayGio())
        dh.vaoDoan(HlsLive.Doan(40, 2.0, "", 2_000_000))                                // nhảy cóc → neo lại
        assertEquals(2_000_000, dh.bayGio())
        dh.vaoDoan(HlsLive.Doan(41, 2.0, "", 2_005_000))                                // lệch > 1 giây → theo giờ đoạn
        assertEquals(2_005_000, dh.bayGio())
    }

    @Test fun ve16kMono() {                                                             // HL7
        val stereo = ShortArray(48_000 * 2) { if (it % 2 == 0) 1000 else 3000 }          // 1 giây 48 kHz stereo
        val m = HlsLive.ve16k(stereo, stereo.size, 2, 48_000)
        assertEquals(16_000, m.size)
        assertTrue(m.all { it.toInt() == 2000 })
        assertEquals(10, HlsLive.ve16k(ShortArray(10) { 5 }, 10, 1, 16_000).size)
        assertEquals(0, HlsLive.ve16k(ShortArray(1), 1, 2, 44_100).size)
    }

    @Test fun khoCauTimTheoGio() {                                                       // HL6
        val k = HlsLive.KhoCau()
        k.them(HlsLive.Cau(10_000, 13_000, "a", "A"))
        k.them(HlsLive.Cau(14_000, 16_000, "b", "B"))
        k.them(HlsLive.Cau(20_000, 22_000, "c", "C"))
        assertNull(k.tim(9_999))
        assertEquals("A", k.tim(10_000)?.dich)
        assertEquals("A", k.tim(13_900)?.dich)                 // giữ thêm sau khi nói xong
        assertEquals("B", k.tim(14_000)?.dich)                 // câu sau tới thì thay ngay, không đè
        assertEquals("B", k.tim(17_400)?.dich)
        assertNull(k.tim(17_600))                              // hết giữ, chưa tới câu sau
        assertEquals("C", k.tim(21_000)?.dich)
        k.xoa(); assertNull(k.tim(21_000)); assertEquals(0L, k.tong)
    }
}
