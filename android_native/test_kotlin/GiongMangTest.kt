package com.dichsongngu.dich_song_ngu

import org.json.JSONObject
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import java.util.Base64

class GiongMangTest {
    @Test fun yeuCauGemini_coCamXucVaGiong() {
        val y = GiongMang.yeuCauGemini("gemini-3.8-flash-lite-tts", "k", "Kore", "Chào bạn!", NguDieu.CamXuc.VUI, "vi", kieuMoi = false)
        assertTrue(y.url.endsWith("/models/gemini-3.8-flash-lite-tts:generateContent"))
        assertEquals("k", y.dau["x-goog-api-key"])
        val o = JSONObject(y.than)
        val text = o.getJSONArray("contents").getJSONObject(0).getJSONArray("parts").getJSONObject(0).getString("text")
        assertTrue(text.contains("cheerfully") && text.contains("Vietnamese") && text.endsWith("Chào bạn!"))
        val g = o.getJSONObject("generationConfig")
        assertEquals("AUDIO", g.getJSONArray("responseModalities").getString(0))
        assertEquals("Kore", g.getJSONObject("speechConfig").getJSONObject("voiceConfig").getJSONObject("prebuiltVoiceConfig").getString("voiceName"))
        val moi = JSONObject(GiongMang.yeuCauGemini("m", "k", "Puck", "x", NguDieu.CamXuc.BUON, "vi", kieuMoi = true).than)
        assertEquals("Puck", moi.getJSONObject("generationConfig").getJSONObject("speechConfig").getJSONObject("voiceConfig").getString("voice"))
    }

    @Test fun docGemini_pcmThoThanhWav() {
        val pcm = ByteArray(4800) { (it % 50).toByte() }
        val json = """{"candidates":[{"content":{"parts":[{"inlineData":{"mimeType":"audio/L16;codec=pcm;rate=24000","data":"${Base64.getEncoder().encodeToString(pcm)}"}}]}}]}"""
        val a = GiongMang.docGemini(json)!!
        assertEquals("wav", a.duoi)
        assertEquals("RIFF", String(a.du, 0, 4)); assertEquals(4800 + 44, a.du.size)
        val tanSo = (a.du[24].toInt() and 255) or ((a.du[25].toInt() and 255) shl 8) or ((a.du[26].toInt() and 255) shl 16)
        assertEquals(24000, tanSo)
    }

    @Test fun docGemini_wavSanThiGiuNguyen() {
        val wav = GiongMang.themDauWav(ByteArray(100), 24000)
        val json = """{"candidates":[{"content":{"parts":[{"text":"ok"},{"inlineData":{"mimeType":"audio/wav","data":"${Base64.getEncoder().encodeToString(wav)}"}}]}}]}"""
        assertEquals(wav.size, GiongMang.docGemini(json)!!.du.size)
        assertNull(GiongMang.docGemini("""{"candidates":[]}"""))
    }

    @Test fun yeuCauEleven_camXucDoiDoOnDinh() {
        val vui = JSONObject(GiongMang.yeuCauEleven("", "xi", "voice123", "Chào!", NguDieu.CamXuc.VUI, "vi").than)
        val nghiem = JSONObject(GiongMang.yeuCauEleven("", "xi", "voice123", "Chào!", NguDieu.CamXuc.NGHIEM, "vi").than)
        assertEquals("eleven_flash_v2_5", vui.getString("model_id")); assertEquals("vi", vui.getString("language_code"))
        assertTrue(vui.getJSONObject("voice_settings").getDouble("stability") < nghiem.getJSONObject("voice_settings").getDouble("stability"))
        val y = GiongMang.yeuCauEleven("", "xi", "voice123", "a", NguDieu.CamXuc.VUI, "vi")
        assertTrue(y.url.contains("/v1/text-to-speech/voice123")); assertEquals("xi", y.dau["xi-api-key"])
    }

    @Test fun docDsEleven_gioiTinh() {
        val ds = GiongMang.docDsEleven("""{"voices":[{"voice_id":"a1","name":"Sarah","labels":{"gender":"female","accent":"american"}},{"voice_id":"b2","name":"Adam","labels":{"gender":"male"}}]}""")
        assertEquals(listOf("nu", "nam"), ds.map { it["gioiTinh"] })
        assertEquals("american", ds[0]["moTa"])
    }
}
