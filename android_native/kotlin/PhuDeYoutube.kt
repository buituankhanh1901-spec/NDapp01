package com.dichsongngu.dich_song_ngu

import org.json.JSONArray
import org.json.JSONObject
import java.io.File
import java.net.HttpURLConnection
import java.net.URL

/** LẤY PHỤ ĐỀ CÓ SẴN CỦA YOUTUBE (bản 1.6.0) — có mốc giờ từng đoạn, để sau này dịch trước rồi phát khớp giờ.
 *  Ghép theo cách của youtube-transcript-api (MIT, github.com/jdepoix/youtube-transcript-api, bản 11/2026):
 *  trang xem video → lấy khoá INNERTUBE → hỏi /youtubei/v1/player với vai app ANDROID → danh sách phụ đề → tải XML.
 *  Chỉ ĐỌC phụ đề công khai để xem cá nhân; không tải video, không đăng lại.
 *
 *  LỖI DỰ KIẾN (mỗi lỗi có bài kiểm tra trong PhuDeYoutubeTest):
 *  K1 link youtu.be/ID?si=…            K2 watch?v=ID&t=…, v không đứng đầu   K3 m./music./www. youtube.com
 *  K4 shorts/ID, live/ID, embed/ID      K5 chia sẻ kèm chữ: "Tên video https://…"  K6 không phải link YouTube
 *  K7 ID phải đúng 11 ký tự [A-Za-z0-9_-], dán thẳng ID cũng nhận
 *  Y1 trang đồng ý cookie (châu Âu) → đặt cookie CONSENT rồi tải lại     Y2 không thấy khoá → dùng khoá công khai dự phòng
 *  Y3 captcha / mã 429 / "not a bot" → biChan                            Y4 video giới hạn tuổi → canDangNhap
 *  Y5 video bị xoá, riêng tư → khongXemDuoc (kèm lý do của YouTube)       Y6 không có phụ đề → khongCoPhuDe
 *  Y7 link phụ đề có &exp=xpe → YouTube đòi PO token → canPoToken         Y8 trả về rỗng / sai dạng → khongDocDuoc
 *  Y9 mất mạng, quá giờ → khongMang (thử lại 1 lần)
 *  P1 &fmt=srv3 phải bỏ để ra XML thường  P2 chữ bị mã hoá 2 lần (&amp;#39;) và có thẻ <i>, <font>
 *  P3 đoạn rỗng → bỏ                      P4 phụ đề tự động chồng giờ nhau → cắt đoạn trước tại đầu đoạn sau
 *  P5 thuộc tính đổi thứ tự / thiếu dur   P6 xuống dòng giữa đoạn → nối bằng dấu cách
 *  C1 chọn phụ đề: người làm đúng tiếng gốc → tự động đúng tiếng gốc → người làm tiếng khác → tự động tiếng khác
 *  C2 mã tiếng dạng en-US, en-GB vẫn khớp "en"
 *  B1 xem lại video đã lấy → đọc từ bộ nhớ đệm, không gọi mạng   B2 bộ nhớ đệm hỏng → xoá, lấy lại
 *  Thêm sau khi các AI soát (DeepSeek, ChatGPT, Gemini qua Nối):
 *  R1 đóng kết nối ở mọi nhánh (disconnect)     R2 tên header Set-Cookie khác hoa thường
 *  R3 baseUrl không bắt đầu bằng http → bỏ       R4 mã &#…; quá giới hạn Unicode → giữ nguyên, không văng app
 *  R5 link chỉ có danh sách phát (list=…) → báo riêng   R6 bộ nhớ đệm theo đúng tiếng người dùng chọn
 *  R7 app ANDROID bị chặn / lỗi → dự phòng: đọc ytInitialPlayerResponse có sẵn trong trang xem (không gọi thêm)
 *  Phần tính toán là hàm thuần (không mạng) → kiểm được trên máy build. */
object PhuDeYoutube {
    const val CHO_MS = 15000
    const val SO_LAN_THU = 2
    const val KHOA_DU_PHONG = "AIzaSyAO_FJ2SlqU8Q4STEHLGCilw_Y9_11qcW8"   // khoá web công khai của YouTube
    private const val TRANG_XEM = "https://www.youtube.com/watch?v="
    private const val PLAYER = "https://www.youtube.com/youtubei/v1/player?key="
    private val VAI_APP = JSONObject().put("client", JSONObject().put("clientName", "ANDROID").put("clientVersion", "20.10.38"))

    data class Doan(val bdMs: Long, val ktMs: Long, val chu: String)
    data class Ranh(val ma: String, val ten: String, val tuDong: Boolean, val url: String)
    data class KetQua(val id: String, val ranh: Ranh?, val cacRanh: List<Ranh>, val doan: List<Doan>, val loi: String = "", val lyDo: String = "", val tuBoNho: Boolean = false)

    // ---------- K: đọc link ----------
    private val ID = Regex("^[A-Za-z0-9_-]{11}$")
    private val MAU_LINK = listOf(
        Regex("""youtu\.be/([A-Za-z0-9_-]{11})"""),
        Regex("""youtube(?:-nocookie)?\.com/(?:shorts|live|embed|v)/([A-Za-z0-9_-]{11})"""),
        Regex("""youtube\.com/watch\?(?:[^\s#]*&)?v=([A-Za-z0-9_-]{11})"""),
    )

    /** R5: link danh sách phát mà không kèm video cụ thể. */
    fun laDanhSachPhat(chu: String) = layId(chu) == null && Regex("""youtube\.com/(?:playlist|watch)\?[^\s]*list=""").containsMatchIn(chu)

    fun layId(chu: String): String? {
        val s = chu.trim()
        if (ID.matches(s)) return s
        for (m in MAU_LINK) m.find(s)?.let { return it.groupValues[1] }
        return null
    }

    // ---------- Y: đọc trang và câu trả lời của YouTube ----------
    fun layKhoa(html: String): String? = Regex(""""INNERTUBE_API_KEY":\s*"([a-zA-Z0-9_-]+)"""").find(html)?.groupValues?.get(1)
    fun laCaptcha(html: String) = html.contains("class=\"g-recaptcha\"")
    fun laTrangDongY(html: String) = html.contains("action=\"https://consent.youtube.com/s\"")
    fun giaTriDongY(html: String): String? = Regex("""name="v" value="(.*?)"""").find(html)?.groupValues?.get(1)

    /** Đọc câu trả lời /player: danh sách phụ đề, hoặc mã lỗi + lý do. */
    fun docDanhSach(json: String): Pair<List<Ranh>, Pair<String, String>?> {
        val d = try { JSONObject(json) } catch (_: Throwable) { return emptyList<Ranh>() to ("khongDocDuoc" to "") }
        d.optJSONObject("playabilityStatus")?.let { p ->
            val tt = p.optString("status"); val lyDo = p.optString("reason")
            if (tt.isNotEmpty() && tt != "OK") {
                val ma = when {
                    tt == "LOGIN_REQUIRED" && lyDo.contains("not a bot") -> "biChan"
                    tt == "LOGIN_REQUIRED" && lyDo.contains("inappropriate") -> "canDangNhap"
                    tt == "LOGIN_REQUIRED" -> "canDangNhap"
                    else -> "khongXemDuoc"
                }
                return emptyList<Ranh>() to (ma to lyDo)
            }
        }
        val ds = d.optJSONObject("captions")?.optJSONObject("playerCaptionsTracklistRenderer")?.optJSONArray("captionTracks")
            ?: return emptyList<Ranh>() to ("khongCoPhuDe" to "")
        val kq = (0 until ds.length()).mapNotNull { ds.optJSONObject(it) }.mapNotNull { c ->
            val url = c.optString("baseUrl").takeIf { it.startsWith("http") }?.replace("&fmt=srv3", "") ?: return@mapNotNull null   // R3
            val ten = c.optJSONObject("name")?.let { n -> n.optJSONArray("runs")?.optJSONObject(0)?.optString("text") ?: n.optString("simpleText") } ?: ""
            Ranh(c.optString("languageCode"), ten, c.optString("kind") == "asr", url)
        }
        return if (kq.isEmpty()) kq to ("khongCoPhuDe" to "") else kq to null
    }

    private fun cungTieng(ma: String, goc: String) = ma.substringBefore('-').equals(goc.substringBefore('-'), ignoreCase = true)

    /** C1, C2 */
    fun chonRanh(ds: List<Ranh>, goc: String): Ranh? =
        ds.firstOrNull { !it.tuDong && cungTieng(it.ma, goc) } ?: ds.firstOrNull { it.tuDong && cungTieng(it.ma, goc) }
            ?: ds.firstOrNull { !it.tuDong } ?: ds.firstOrNull()

    fun canPoToken(r: Ranh) = r.url.contains("&exp=xpe")

    /** R7: cắt khối JSON ytInitialPlayerResponse = {...}; trong trang xem (đếm ngoặc, bỏ qua ngoặc nằm trong chuỗi). */
    fun layPlayerTrongTrang(html: String): String? {
        val dau = Regex("""ytInitialPlayerResponse\s*=\s*\{""").find(html) ?: return null
        val bd = dau.range.last
        var sau = 0; var trongChuoi = false; var thoat = false
        for (i in bd until html.length) {
            val c = html[i]
            if (trongChuoi) { if (thoat) thoat = false else if (c == '\\') thoat = true else if (c == '"') trongChuoi = false; continue }
            when (c) { '"' -> trongChuoi = true; '{' -> sau++; '}' -> { sau--; if (sau == 0) return html.substring(bd, i + 1) } }
        }
        return null
    }

    // ---------- P: đọc XML phụ đề ----------
    private val THE_TEXT = Regex("""<text\b([^>]*?)(?:/>|>(.*?)</text>)""", RegexOption.DOT_MATCHES_ALL)
    private val THUOC_TINH = Regex("""(\w+)="([^"]*)"""")
    private val THE_HTML = Regex("<[^>]*>")

    private fun kyTu(so: Int?, goc: String) = if (so != null && so in 1..0x10FFFF) String(Character.toChars(so)) else goc   // R4

    fun giaiMa(s: String): String {
        var r = s
        repeat(2) {                                                     // P2: YouTube hay mã hoá 2 lần
            r = r.replace(Regex("&#(\\d{1,7});")) { m -> kyTu(m.groupValues[1].toIntOrNull(), m.value) }
                .replace(Regex("&#[xX]([0-9a-fA-F]{1,6});")) { m -> kyTu(m.groupValues[1].toIntOrNull(16), m.value) }
                .replace("&quot;", "\"").replace("&apos;", "'").replace("&lt;", "<").replace("&gt;", ">").replace("&nbsp;", " ").replace("&amp;", "&")
        }
        return r
    }

    fun docXml(xml: String): List<Doan> {
        val tho = THE_TEXT.findAll(xml).mapNotNull { m ->
            val tt = THUOC_TINH.findAll(m.groupValues[1]).associate { it.groupValues[1] to it.groupValues[2] }
            val bd = tt["start"]?.toDoubleOrNull() ?: return@mapNotNull null
            val dai = tt["dur"]?.toDoubleOrNull() ?: 0.0                    // P5
            val chu = giaiMa(m.groupValues[2]).replace(THE_HTML, "").replace(Regex("\\s+"), " ").trim()   // P2, P6
            if (chu.isEmpty()) null else Doan((bd * 1000).toLong(), ((bd + dai) * 1000).toLong(), chu)    // P3
        }.sortedBy { it.bdMs }.toList()
        return tho.mapIndexed { i, d ->                                    // P4
            val sau = tho.getOrNull(i + 1)?.bdMs
            if (sau != null && d.ktMs > sau && sau > d.bdMs) d.copy(ktMs = sau) else d
        }
    }

    // ---------- B: bộ nhớ đệm ----------
    fun tepDem(thuMuc: File, id: String, ma: String) = File(thuMuc, "yt_${id}_${ma.replace(Regex("[^A-Za-z0-9-]"), "")}.json")

    fun ghiDem(f: File, r: KetQua) {
        try {
            val ds = JSONArray(); r.doan.forEach { ds.put(JSONArray().put(it.bdMs).put(it.ktMs).put(it.chu)) }
            val rr = r.ranh!!
            f.parentFile?.mkdirs()
            f.writeText(JSONObject().put("ma", rr.ma).put("ten", rr.ten).put("tuDong", rr.tuDong).put("doan", ds).toString())
        } catch (e: Throwable) { NhatKy.loi("Ghi bộ nhớ đệm phụ đề", e) }
    }

    fun docDem(f: File, id: String): KetQua? {
        if (!f.exists()) return null
        return try {
            val o = JSONObject(f.readText()); val ds = o.getJSONArray("doan")
            val doan = (0 until ds.length()).map { val a = ds.getJSONArray(it); Doan(a.getLong(0), a.getLong(1), a.getString(2)) }
            if (doan.isEmpty()) throw IllegalStateException("rỗng")
            val r = Ranh(o.getString("ma"), o.optString("ten"), o.optBoolean("tuDong"), "")
            KetQua(id, r, listOf(r), doan, tuBoNho = true)
        } catch (e: Throwable) { NhatKy.loi("Bộ nhớ đệm phụ đề hỏng, lấy lại", e); f.delete(); null }   // B2
    }

    // ---------- Mạng ----------
    private class Phien { val banh = linkedMapOf<String, String>() }

    private fun goi(p: Phien, url: String, than: String? = null): Pair<Int, String> {
        val c = URL(url).openConnection() as HttpURLConnection
        try {
            c.connectTimeout = CHO_MS; c.readTimeout = CHO_MS
            c.setRequestProperty("Accept-Language", "en-US")
            c.setRequestProperty("User-Agent", "Mozilla/5.0 (Linux; Android 15) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0 Mobile Safari/537.36")
            if (p.banh.isNotEmpty()) c.setRequestProperty("Cookie", p.banh.entries.joinToString("; ") { "${it.key}=${it.value}" })
            if (than != null) {
                c.requestMethod = "POST"; c.doOutput = true
                c.setRequestProperty("Content-Type", "application/json")
                c.outputStream.use { it.write(than.toByteArray()) }
            }
            val ma = c.responseCode
            // R2: tên header có thể là "Set-Cookie" hoặc "set-cookie"
            c.headerFields.entries.filter { it.key?.equals("Set-Cookie", ignoreCase = true) == true }.flatMap { it.value }.forEach { s ->
                s.substringBefore(';').split('=', limit = 2).takeIf { it.size == 2 }?.let { p.banh[it[0].trim()] = it[1] }
            }
            val chu = (if (ma < 400) c.inputStream else c.errorStream)?.bufferedReader()?.use { it.readText() } ?: ""
            return ma to chu
        } finally {
            c.disconnect()                                              // R1: đóng kết nối ở mọi nhánh
        }
    }

    private fun goiThuLai(p: Phien, url: String, than: String? = null): Pair<Int, String> {
        var cuoi: Throwable? = null
        repeat(SO_LAN_THU) { try { return goi(p, url, than) } catch (e: java.io.IOException) { cuoi = e } }   // Y9
        throw cuoi ?: java.io.IOException("không gọi được")
    }

    /** Lấy phụ đề của một video. thuMucDem = null thì không dùng bộ nhớ đệm. Chạy ở luồng phụ. */
    fun lay(link: String, goc: String, thuMucDem: File?, boQuaDem: Boolean = false): KetQua {
        val id = layId(link) ?: return KetQua("", null, emptyList(), emptyList(), if (laDanhSachPhat(link)) "laDanhSachPhat" else "khongPhaiLink")
        val t0 = System.currentTimeMillis()
        // B1, R6: tệp đệm đặt theo tiếng người dùng chọn (bên trong ghi tiếng thật đã lấy)
        if (!boQuaDem) thuMucDem?.let { docDem(tepDem(it, id, goc), id) }?.let { k ->
            NhatKy.tt("Phụ đề $id: lấy từ bộ nhớ đệm, ${k.doan.size} đoạn")
            // (bản đệm chỉ giữ rãnh đã chọn, không đủ để biết video có phụ đề tự động tiếng gốc hay không → không đánh dấu ở đây)
            return k
        }
        val p = Phien()
        try {
            var (ma, html) = goiThuLai(p, TRANG_XEM + id)
            if (ma == 429 || laCaptcha(html)) return loi(id, "biChan", "trang xem mã $ma")             // Y3
            if (laTrangDongY(html)) {                                                                   // Y1
                giaTriDongY(html)?.let { p.banh["CONSENT"] = "YES+$it" }
                html = goiThuLai(p, TRANG_XEM + id).second
            }
            if (laTrangDongY(html)) NhatKy.tt("Phụ đề $id: vẫn là trang đồng ý sau khi đặt cookie, thử tiếp")
            val khoa = layKhoa(html) ?: KHOA_DU_PHONG.also { NhatKy.tt("Phụ đề $id: không thấy khoá trên trang, dùng khoá dự phòng") }   // Y2
            val (ma2, json) = goiThuLai(p, PLAYER + khoa, JSONObject().put("context", VAI_APP).put("videoId", id).toString())
            var (ds, l) = when {
                ma2 == 429 -> emptyList<Ranh>() to ("biChan" to "player mã 429")
                ma2 >= 400 -> emptyList<Ranh>() to ("khongDocDuoc" to "player mã $ma2")
                else -> docDanhSach(json)
            }
            var r = if (l == null) chonRanh(ds, goc) else null
            var duong = "android"
            // R7: đường app ANDROID hỏng (không phải do video) → đọc bản có sẵn trong trang xem
            if ((l?.first ?: "") in DOI_DUONG || (r != null && canPoToken(r))) {
                val tr = layPlayerTrongTrang(html)?.let { docDanhSach(it) }
                NhatKy.tt("Phụ đề $id: đường android lỗi ${l?.first ?: "canPoToken"} ${l?.second?.take(60) ?: ""}, thử trang xem: ${if (tr == null) "không có" else tr.second?.first ?: "${tr.first.size} rãnh"}")
                if (tr != null && tr.second == null) { ds = tr.first; l = null; r = chonRanh(ds, goc); duong = "trang" }
            }
            if (l != null) return loi(id, l.first, l.second)
            if (r == null) return loi(id, "khongCoPhuDe", "")
            if (canPoToken(r)) return loi(id, "canPoToken", "")                                         // Y7
            val (ma3, xml) = goiThuLai(p, r.url)
            if (ma3 == 429) return loi(id, "biChan", "phụ đề mã 429")
            val doan = docXml(xml)
            if (doan.isEmpty()) return loi(id, "khongDocDuoc", "phụ đề rỗng, mã $ma3, ${xml.length} ký tự")   // Y8
            val kq = KetQua(id, r, ds, doan)
            NhatKy.tt("Phụ đề $id: đường $duong, ${ds.size} rãnh [${ds.joinToString(",") { it.ma + if (it.tuDong) "(tự động)" else "" }}], chọn ${r.ma}${if (r.tuDong) " tự động" else ""}, " +
                "${doan.size} đoạn, dài ${doan.last().ktMs / 1000}s, ${System.currentTimeMillis() - t0}ms")
            thuMucDem?.let { ghiDem(tepDem(it, id, goc), kq) }
            thuMucDem?.let { luuTu(p, it, id, ds, goc) }                                   // 1.6.7: giờ từng chữ cho lồng tiếng
            return kq
        } catch (e: java.io.IOException) {
            NhatKy.loiMang("Phụ đề $id", e)
            return loi(id, "khongMang", e.javaClass.simpleName)
        }
    }

    // ---------- 1.6.7: GIỜ TỪNG CHỮ (json3 của phụ đề tự động) ----------
    //  W1 chỉ phụ đề tự động (asr) mới có giờ từng chữ → lấy rãnh tự động đúng tiếng gốc, kể cả khi chữ dịch lấy từ rãnh người làm
    //  W2 lỗi gì cũng không làm hỏng việc lấy phụ đề (chỉ ghi nhật ký)     W3 tệp đệm riêng tu_<id>.json3
    fun tepTu(thuMuc: File, id: String) = File(thuMuc, "tu_${id.replace(Regex("[^A-Za-z0-9_-]"), "")}.json3")

    private fun luuTu(p: Phien, thuMuc: File, id: String, ds: List<Ranh>, goc: String) {
        try {
            val r = ds.firstOrNull { it.tuDong && cungTieng(it.ma, goc) } ?: run { NhatKy.tt("Giờ từng chữ $id: không có phụ đề tự động tiếng $goc"); danhDauKhong(thuMuc, id); return }
            if (canPoToken(r)) { NhatKy.tt("Giờ từng chữ $id: cần PO token, bỏ"); danhDauKhong(thuMuc, id); return }
            val (ma, js) = goiThuLai(p, r.url.replace(Regex("&fmt=[a-z0-9]+"), "") + "&fmt=json3")
            val tu = if (ma < 400) TuNoi.docJson3(js) else emptyList()
            if (tu.isEmpty()) { NhatKy.tt("Giờ từng chữ $id: mã $ma, không đọc được"); if (ma < 400) danhDauKhong(thuMuc, id); return }   // lỗi mạng/429 thì không đánh dấu vĩnh viễn
            tepTu(thuMuc, id).writeText(js)
            NhatKy.tt("Giờ từng chữ $id: ${tu.size} chữ từ rãnh ${r.ma} tự động")
        } catch (e: Throwable) { NhatKy.loi("Giờ từng chữ $id", e) }                       // W2
    }

    // 1.9.7 (hộp đen 18/12: mỗi lần bật lồng tiếng lại lấy phụ đề lần 2, mất 3–10 giây): video KHÔNG có giờ từng chữ
    // thì ghi dấu "không có" → lần sau biết ngay, không chờ 10 giây rồi lấy lại cả phụ đề.
    fun tepKhongTu(thuMuc: File, id: String) = File(thuMuc, "tu_${id.replace(Regex("[^A-Za-z0-9_-]"), "")}.khong")
    private fun danhDauKhong(thuMuc: File, id: String) { try { tepKhongTu(thuMuc, id).writeText("") } catch (_: Throwable) {} }

    /** Giờ từng chữ của video (đọc tệp đệm; chưa có thì lấy lại phụ đề một lần, bỏ qua đệm). Chạy ở luồng phụ. */
    fun layTu(id: String, goc: String, thuMuc: File): List<TuNoi.Tu> {
        val f = tepTu(thuMuc, id); val khong = tepKhongTu(thuMuc, id)
        var cho = 0
        while (!f.exists() && !khong.exists() && cho++ < 40) Thread.sleep(250)   // 1.6.7.2: lần lấy phụ đề lúc mở video thường đang ghi tệp này
        if (khong.exists() && !f.exists()) return emptyList()                     // 1.9.7
        if (!f.exists()) lay(id, goc, thuMuc, boQuaDem = true)
        return if (f.exists()) TuNoi.docJson3(f.readText()) else emptyList()
    }

    /** Lỗi do đường gọi (không phải do video) → đáng thử đường dự phòng. */
    private val DOI_DUONG = setOf("biChan", "khongDocDuoc", "canDangNhap")

    private fun loi(id: String, ma: String, lyDo: String): KetQua {
        NhatKy.loi("Phụ đề $id: $ma ${lyDo.take(120)}")
        return KetQua(id, null, emptyList(), emptyList(), ma, lyDo)
    }

    /** Gói kết quả gửi sang giao diện. */
    fun choGiaoDien(k: KetQua): Map<String, Any?> = mapOf(
        "id" to k.id, "loi" to k.loi, "lyDo" to k.lyDo, "tuBoNho" to k.tuBoNho,
        "ma" to k.ranh?.ma, "ten" to k.ranh?.ten, "tuDong" to k.ranh?.tuDong,
        "cacRanh" to k.cacRanh.map { it.ma + if (it.tuDong) " (tự động)" else "" },
        "bd" to k.doan.map { it.bdMs }, "kt" to k.doan.map { it.ktMs }, "chu" to k.doan.map { it.chu },
    )
}
