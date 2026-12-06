package com.dichsongngu.dich_song_ngu

import org.json.JSONObject
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import java.net.ServerSocket
import kotlin.concurrent.thread

class AiDichTest {
    private val openai = AiDich.CauHinh("openai", "https://api.groq.com/openai/v1/chat/completions", "khoa-bi-mat", "llama-3.3-70b-versatile")
    private val claude = AiDich.CauHinh("anthropic", "https://api.anthropic.com/v1/messages", "sk-ant", "claude-haiku-5-5")

    @Test fun yeuCauOpenAi_coNguCanhVaKhoa() {
        val y = AiDich.taoYeuCau(openai, "it was muddy", listOf("a", "b", "c", "we sat by the bank"), "en", "vi")
        assertEquals("Bearer khoa-bi-mat", y.dau["Authorization"])
        val o = JSONObject(y.than)
        assertEquals("llama-3.3-70b-versatile", o.getString("model"))
        val m = o.getJSONArray("messages")
        assertTrue(m.getJSONObject(0).getString("content").contains("Vietnamese"))
        val nd = m.getJSONObject(1).getString("content")
        assertTrue(nd.contains("we sat by the bank") && nd.endsWith("CURRENT line:\nit was muddy"))
        assertTrue("chỉ giữ 3 câu ngữ cảnh", !nd.contains("- a\n"))
        assertTrue(!o.has("reasoning_effort"))
    }

    @Test fun yeuCauGeminiFlash_tatSuyNghi() {
        val g = openai.copy(url = "https://generativelanguage.googleapis.com/v1beta/openai/chat/completions", model = "gemini-flash-latest")
        assertEquals("none", JSONObject(AiDich.taoYeuCau(g, "x", emptyList(), "en", "vi").than).getString("reasoning_effort"))
        val l = g.copy(model = "gemini-flash-lite-latest")
        assertEquals("low", JSONObject(AiDich.taoYeuCau(l, "x", emptyList(), "en", "vi").than).getString("reasoning_effort"))
    }

    @Test fun yeuCauGemini_giamSuyNghi() {
        val g = openai.copy(url = "https://generativelanguage.googleapis.com/v1beta/openai/chat/completions")
        assertEquals("low", JSONObject(AiDich.taoYeuCau(g, "x", emptyList(), "en", "vi").than).getString("reasoning_effort"))
    }

    @Test fun yeuCauClaude_dungDinhDang() {
        val y = AiDich.taoYeuCau(claude, "hello", emptyList(), "en", "vi")
        assertEquals("sk-ant", y.dau["x-api-key"]); assertEquals("2023-06-01", y.dau["anthropic-version"])
        val o = JSONObject(y.than)
        assertTrue(o.getString("system").contains("Vietnamese"))
        assertEquals("CURRENT line:\nhello", o.getJSONArray("messages").getJSONObject(0).getString("content"))
    }

    @Test fun docKetQua_haiKieu() {
        assertEquals("Bờ sông lầy lội.", AiDich.docKetQua("openai", """{"choices":[{"message":{"role":"assistant","content":"\"Bờ sông lầy lội.\""}}]}"""))
        assertEquals("Xin chào", AiDich.docKetQua("anthropic", """{"content":[{"type":"text","text":"Xin chào"}],"stop_reason":"end_turn"}"""))
        assertEquals("Đúng rồi", AiDich.docKetQua("openai", """{"choices":[{"message":{"content":"<think>hmm bank = river</think>\nĐúng rồi\n(ghi chú)"}}]}"""))
        assertNull(AiDich.docKetQua("openai", """{"choices":[]}"""))
    }

    @Test fun dsMoHinh_docDuocCaGemini() {
        assertEquals(listOf("a", "b"), AiDich.docDsMoHinh("""{"data":[{"id":"b"},{"id":"a"}]}"""))
        assertEquals(listOf("gemini-flash-latest"), AiDich.docDsMoHinh("""{"data":[{"id":"models/gemini-flash-latest"}]}"""))
    }

    @Test fun moTaLoi_deHieu() {
        assertTrue(AiDich.moTaLoi(401, """{"error":{"message":"Invalid API Key"}}""").startsWith("Khoá sai"))
        assertTrue(AiDich.moTaLoi(429, "").startsWith("Hết lượt"))
    }

    /** Gọi thật qua mạng tới máy chủ giả: kiểm tra gửi đúng khoá, đọc đúng câu trả lời, lỗi 401 trả null. */
    @Test fun goiThat_mayChuGia() {
        val ss = ServerSocket(0); val nhan = mutableListOf<String>()
        thread(isDaemon = true) {
            repeat(2) { lan ->
                val sk = ss.accept(); val vao = sk.getInputStream()
                fun dong(): String { val o = java.io.ByteArrayOutputStream(); while (true) { val c = vao.read(); if (c < 0 || c == '\n'.code) break; if (c != '\r'.code) o.write(c) }; return o.toString("UTF-8") }
                var dai = 0; val dau = StringBuilder()
                while (true) { val d = dong(); if (d.isEmpty()) break; dau.append(d).append('\n'); if (d.startsWith("Content-Length:", true)) dai = d.substringAfter(':').trim().toInt() }
                val buf = ByteArray(dai); var da = 0; while (da < dai) { val n = vao.read(buf, da, dai - da); if (n < 0) break; da += n }   // đọc theo byte (tiếng Việt nhiều byte)
                synchronized(nhan) { nhan += dau.toString() + String(buf, Charsets.UTF_8) }
                val (ma, than) = if (lan == 0) 200 to """{"choices":[{"message":{"content":"Bờ sông"}}]}""" else 401 to """{"error":{"message":"bad key"}}"""
                val b = than.toByteArray()
                sk.getOutputStream().apply { write("HTTP/1.1 $ma X\r\nContent-Type: application/json\r\nContent-Length: ${b.size}\r\nConnection: close\r\n\r\n".toByteArray()); write(b); flush() }
                sk.close()
            }
        }
        val ch = openai.copy(url = "http://127.0.0.1:${ss.localPort}/v1/chat/completions")
        assertEquals("Bờ sông", AiDich.dich(ch, "the bank", emptyList(), "en", "vi"))
        val loi = arrayOf("")
        assertNull(AiDich.dich(ch, "x", emptyList(), "en", "vi", loi))
        assertTrue(loi[0].startsWith("Khoá sai"))
        ss.close()
        assertTrue(nhan[0].contains("Authorization: Bearer khoa-bi-mat") && nhan[0].contains("\"model\":\"llama-3.3-70b-versatile\""))
    }
}
