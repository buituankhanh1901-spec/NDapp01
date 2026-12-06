package com.dichsongngu.dich_song_ngu

import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test
import java.io.File

class LuuPhuDeTest {
    @Test fun ghiDanTungCau_dungDinhDang() {
        val f = File.createTempFile("phude", ".srt")
        val p = LuuPhuDe(f)
        p.them(1000, 4500, "We sat by the river bank", "Chúng tôi ngồi bên bờ sông.")
        p.them(4000, 4200, "and the water\nwas clear", "Nước rất trong.")        // chồng lên câu trước, quá ngắn, có xuống dòng
        assertTrue("đã ghi ra file ngay (chưa cần đóng)", f.readText().contains("bờ sông"))
        p.dong()
        val t = f.readText()
        assertEquals("1\n00:00:01,000 --> 00:00:04,500\nWe sat by the river bank\nChúng tôi ngồi bên bờ sông.\n\n" +
            "2\n00:00:04,500 --> 00:00:05,700\nand the water was clear\nNước rất trong.\n\n", t)
        assertEquals(2, p.soCau)
        assertEquals("01:02:03,004", LuuPhuDe.gio(3723004))
        f.delete()
    }

    @Test fun xemLau_khongGiuTrongBoNho() {
        val f = File.createTempFile("phude", ".srt")
        val p = LuuPhuDe(f)
        repeat(3000) { p.them(it * 3000L, it * 3000L + 2500, "sentence number $it of a long video", "câu số $it của video dài") }
        p.dong()
        assertEquals(3000, p.soCau)
        assertTrue("2,5 giờ phụ đề chỉ vài trăm KB trên máy", f.length() in 100_000..400_000)
        f.delete()
    }

    @Test fun soThuatNgu_nhoQuaLanXem_chiGuiMucLienQuan() {
        val so = SoThuatNgu(toiDa = 3)
        so.them(mapOf("Nexora" to "Nexora", "CEO" to "giám đốc điều hành", "x" to "quá ngắn"), 1)
        assertEquals(2, so.size)
        val so2 = SoThuatNgu.tuJson(so.json(), 3)                      // lần xem sau đọc lại
        assertEquals(mapOf("CEO" to "giám đốc điều hành"), so2.lienQuan("The ceo said hello"))
        assertTrue("khớp cả từ, không khớp giữa chữ", so2.lienQuan("Nexoras and CEOs").isEmpty())
        so2.them(mapOf("Tony" to "Tony", "Iron Man" to "Người Sắt"), 2)
        assertEquals("quá 3 mục thì bỏ mục cũ nhất", 3, so2.size)
        assertTrue(so2.lienQuan("Nexora").isEmpty())
        so2.them(mapOf("Iron Man" to "Người Sắt"), 3)
        assertEquals(2, so2.tatCa().first { it.goc == "Iron Man" }.lan)
        so2.xoa("iron man"); assertEquals(2, so2.size)
    }

    @Test fun soThuatNgu_guiKemChoAi_vaHocThem() {
        val so = SoThuatNgu(); so.them(mapOf("Mekong" to "Mê Kông", "bank" to "ngân hàng"), 1)
        val ghi = mutableListOf<String>()
        val t = ThongDich("skill", "", false, goiAi = { nd -> ghi += nd; """{"dich":"Sông Mê Kông.","camxuc":"binhthuong","con_lai":"","thuat_ngu":{"Cần Thơ":"Cần Thơ"}}""" },
            duPhong = { null }, so = so)
        t.xuLy("the Mekong river")
        assertTrue(ghi[0].contains("Thuật ngữ từ lần xem trước (tham khảo):\nMekong = Mê Kông"))
        assertTrue("mục không có trong đoạn thì không gửi", !ghi[0].contains("ngân hàng"))
        assertEquals("Cần Thơ", so.lienQuan("đến Cần Thơ")["Cần Thơ"])
    }

    @Test fun loiDoBamDung_khongTinhLaLoi() {
        assertTrue(NhatKy.laDoDung(java.io.InterruptedIOException("thread interrupted")))
        assertTrue(!NhatKy.laDoDung(java.net.SocketTimeoutException("timeout")))
        assertTrue(!NhatKy.laDoDung(java.io.IOException("x")))
    }

    @Test fun hanMucWhisper_khongVuotGioiHanMienPhi() {
        val h = NgheWhisper.HanMuc(batDau = 0)
        var gio = 0L; var dem = 0
        // nói liền 1 giờ, cứ 0,5 giây có đoạn mới chờ gửi
        while (gio < 3_600_000) { if (h.duocGui(gio)) { h.dung(gio); dem++ }; gio += 500 }
        assertTrue("1 giờ gửi $dem lần", dem in 590..605)
        assertTrue("tính tối thiểu 10 giây/lần vẫn dưới 7.200 giây/giờ", dem * 10 < 7200)
        val h2 = NgheWhisper.HanMuc(batDau = 0)
        assertTrue(h2.duocGui(0)); h2.dung(0); h2.dung(0); h2.dung(0)
        assertTrue("dồn được 3 lần khi vừa ngừng nói, lần 4 phải chờ", !h2.duocGui(100))
        assertTrue(h2.duocGui(6100))
        h2.phat(7000)
        assertTrue("bị báo gọi quá nhiều thì nghỉ 20 giây", !h2.duocGui(20000) && h2.duocGui(33100))
    }

    @Test fun demToken_coPhanDem() {
        val o = org.json.JSONObject("""{"usage":{"prompt_tokens":1800,"completion_tokens":60,"prompt_tokens_details":{"cached_tokens":1536}}}""")
        assertTrue(AiDich.moTaToken(o).startsWith(" token vào=1800 (đệm 1536) ra=60"))
        assertEquals("", AiDich.moTaToken(org.json.JSONObject("{}")))
    }
}
