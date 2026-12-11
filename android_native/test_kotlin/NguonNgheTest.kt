package com.dichsongngu.dich_song_ngu

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class NguonNgheTest {
    @Test fun docVietCauHinh() {
        assertEquals(NguonNghe.MAC_DINH, NguonNghe.doc(null))
        assertEquals(NguonNghe.MAC_DINH, NguonNghe.doc("rác"))
        val ds = NguonNghe.doc("may:1:1,groq:0:0")
        assertEquals(listOf("may", "groq", "gemini"), ds.map { it.id })    // thiếu gemini → thêm cuối, đang tắt
        assertEquals(false, ds[2].bat)
        assertEquals("may:1:1,groq:0:0,gemini:0:1", NguonNghe.viet(ds))
    }

    @Test fun chuyenTheoThuTuKhiHetLuot() {                                        // NN1
        val c = NguonNghe.Chuoi(NguonNghe.MAC_DINH)
        assertEquals("groq", c.dang())
        assertEquals("gemini", c.danhDau("groq", "het", 1000))
        val sk = c.suKienSau(1)
        assertEquals(listOf("gemini"), sk.map { it.id })
        assertTrue(sk[0].bao)                                                       // gemini bật chuông
        assertEquals("may", c.danhDau("gemini", "thieu", 2000))                     // NN2
        assertEquals("het", c.trangThai("groq")); assertEquals("thieu", c.trangThai("gemini"))
    }

    @Test fun thuTuDoNguoiDungXep() {
        val c = NguonNghe.Chuoi(NguonNghe.doc("gemini:1:0,groq:1:1,may:0:1"))
        assertEquals("gemini", c.dang())
        assertEquals("groq", c.danhDau("gemini", "het", 0))
        assertNull(c.danhDau("groq", "het", 0))                                     // NN4: may đang tắt → hết nguồn
    }

    @Test fun mayChuaTaiGoi() {                                                     // NN3
        val c = NguonNghe.Chuoi(NguonNghe.doc("groq:1:0,may:1:1,gemini:0:1"))
        c.danhDau("groq", "het", 0)
        assertEquals("may", c.dang())
        assertNull(c.danhDau("may", "tai", 0))
        assertEquals("may", c.sanSang("may", 10))                                    // tải xong
    }

    @Test fun tuQuayVeSauChuKy() {                                                  // NN5
        val c = NguonNghe.Chuoi(NguonNghe.MAC_DINH, quayVe = true)
        c.danhDau("groq", "het", 0)
        assertEquals("gemini", c.nhip(NguonNghe.CHU_KY_MS - 1))
        assertEquals("groq", c.nhip(NguonNghe.CHU_KY_MS))
        val sk = c.suKien.last()
        assertEquals("groq", sk.id); assertTrue(sk.quayVe); assertTrue(sk.bao)    // quay về luôn báo dù groq tắt chuông

        val k = NguonNghe.Chuoi(NguonNghe.MAC_DINH, quayVe = false)
        k.danhDau("groq", "het", 0)
        assertEquals("gemini", k.nhip(NguonNghe.CHU_KY_MS * 5))                     // tắt "tự quay về"
    }

    @Test fun doiCauHinhGiuaChung() {                                               // NN6
        val c = NguonNghe.Chuoi(NguonNghe.MAC_DINH)
        assertEquals("may", c.doiCauHinh(NguonNghe.doc("may:1:1,groq:1:0,gemini:1:1"), true, 0))
        assertEquals("may", c.suKien.last().id)
        val so = c.suKien.size
        c.doiCauHinh(NguonNghe.doc("may:1:0,groq:1:0,gemini:1:1"), true, 0)          // chỉ đổi chuông → không có sự kiện
        assertEquals(so, c.suKien.size)
    }

    @Test fun maLoi() {
        assertEquals("het", NguonNghe.theoMaLoi(429))
        assertEquals("thieu", NguonNghe.theoMaLoi(401))
        assertEquals("thieu", NguonNghe.theoMaLoi(403))
        assertNull(NguonNghe.theoMaLoi(500)); assertNull(NguonNghe.theoMaLoi(0))
    }

    @Test fun maLoi_geminiKhoaSaiTra400() {                                        // 1.7.8 lỗi 4
        val than = """{"error":{"code":400,"message":"API key not valid. Please pass a valid API key.","status":"INVALID_ARGUMENT","details":[{"reason":"API_KEY_INVALID"}]}}"""
        assertEquals("thieu", NguonNghe.theoMaLoi(400, than))
        assertEquals("thieu", NguonNghe.theoMaLoi(400, "Lỗi 400 (API key not valid. Please pass a valid API key.)"))   // dạng AiDich.moTaLoi
        assertNull(NguonNghe.theoMaLoi(400, "Lỗi 400 (Request payload size exceeds the limit)"))                        // 400 khác: lỗi tạm
        assertNull(NguonNghe.theoMaLoi(400))
        assertNull(NguonNghe.theoMaLoi(500, than))
    }

    @Test fun dauCauTheoNguon() {                                                   // 1.7.8 lỗi 3
        assertEquals(false, NguonNghe.coDauCau("may"))                              // Vosk: chữ thường, không dấu câu
        assertEquals(true, NguonNghe.coDauCau("groq"))
        assertEquals(true, NguonNghe.coDauCau("gemini"))
    }

    @Test fun docSuKienKhiDangGhi() {                                               // 1.7.8 lỗi 6
        val c = NguonNghe.Chuoi(NguonNghe.MAC_DINH)
        val loi = java.util.concurrent.atomic.AtomicReference<Throwable?>(null)
        val ghi = Thread {
            for (i in 0 until 20_000) { c.danhDau("groq", "het", i * 2L); c.sanSang("groq", i * 2L + 1) }
        }
        ghi.start()
        try { while (ghi.isAlive) c.suKienSau(0).map { it.id } } catch (e: Throwable) { loi.set(e) }
        ghi.join()
        assertNull(loi.get())
        assertTrue(c.suKienSau(0).size in 1..20)
    }
}
