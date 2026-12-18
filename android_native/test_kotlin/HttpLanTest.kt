package com.dichsongngu.dich_song_ngu

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

/** 1.9.7 C1: HTTP tới máy trong mạng nhà qua Socket. */
class HttpLanTest {
    private fun doc(s: String) = HttpLan.docTraLoi(s.toByteArray(Charsets.UTF_8).inputStream())

    @Test fun hl1_chiMangNha() {
        assertTrue(HttpLan.dungDuongNay("http://192.168.1.20:49152/desc.xml"))
        assertTrue(HttpLan.dungDuongNay("http://10.0.0.5:11434/v1/chat/completions"))
        assertTrue(HttpLan.dungDuongNay("http://172.20.1.1/x"))
        assertFalse(HttpLan.dungDuongNay("https://192.168.1.20/x"))
        assertFalse(HttpLan.dungDuongNay("http://8.8.8.8/x"))
        assertFalse(HttpLan.dungDuongNay("http://example.com/x"))
        assertFalse(HttpLan.dungDuongNay("http://127.0.0.1:47801/x"))
        assertFalse(HttpLan.dungDuongNay("http://172.40.1.1/x"))
    }

    @Test fun hl2_contentLength() {
        val than = "<a>TV ổ</a>"
        val r = doc("HTTP/1.1 200 OK\r\nContent-Type: text/xml\r\nContent-Length: ${than.toByteArray().size}\r\n\r\n${than}THỪA")
        assertEquals(200, r.ma); assertEquals(than, r.than)
    }

    @Test fun hl2_chunked() {
        val r = doc("HTTP/1.1 200 OK\r\nTransfer-Encoding: chunked\r\n\r\n5\r\nHello\r\n6;x=1\r\n world\r\n0\r\n\r\n")
        assertEquals("Hello world", r.than)
    }

    @Test fun hl2_docToiKhiDong() {
        assertEquals("abc", doc("HTTP/1.0 200 OK\r\nServer: x\r\n\r\nabc").than)
    }

    @Test fun hl3_maLoi() {
        val r = doc("HTTP/1.1 500 Internal\r\nContent-Length: 5\r\n\r\nerror")
        assertEquals(500, r.ma); assertEquals("error", r.than)
    }

    @Test fun hl4_catThanQuaLon() {
        val to = "x".repeat(5 * 1024 * 1024)
        val r = doc("HTTP/1.1 200 OK\r\n\r\n$to")
        assertEquals(4 * 1024 * 1024, r.than.length)
    }
}
