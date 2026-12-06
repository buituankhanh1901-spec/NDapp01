package com.dichsongngu.dich_song_ngu

import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

// 1.6.14: máy chủ nội bộ (Q8) và ai được điều khiển trình phát (Q3)
class AnToan1614Test {
    @Test fun mayNoiBo_dung() {
        for (u in listOf("http://localhost:11434/v1", "http://127.0.0.1:8080", "http://10.0.2.2:1234/x",
            "http://192.168.1.5:11434", "http://10.1.2.3", "http://172.16.0.9", "http://172.31.255.1")) {
            assertTrue(u, laMayNoiBo(u))
        }
    }

    @Test fun mayNoiBo_khongNhamMayNgoai() {
        for (u in listOf("https://api.groq.com/openai/v1", "http://localhost.evil.com", "http://172.32.0.1",
            "http://192.168.1.5.evil.com", "http://evil.com/?h=127.0.0.1", "", "khong-phai-url", "http://11.0.0.1")) {
            assertFalse(u, laMayNoiBo(u))
        }
    }

    @Test fun dieuKhien_chiChoNguoiTinCay() {
        val minh = "com.dichsongngu.dich_song_ngu"
        assertTrue(choPhepDieuKhien(true, "com.la", minh))
        assertTrue(choPhepDieuKhien(false, minh, minh))
        assertTrue(choPhepDieuKhien(false, "com.android.systemui", minh))
        assertTrue(choPhepDieuKhien(false, "com.android.bluetooth", minh))
        assertFalse(choPhepDieuKhien(false, "com.app.la", minh))
        assertFalse(choPhepDieuKhien(false, "", minh))
    }
}
