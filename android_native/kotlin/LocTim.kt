package com.dichsongngu.dich_song_ngu


/**
 * 1.7.3.8: bộ lọc tìm kiếm của YouTube (mã "sp" — protobuf base64, giống trên youtube.com).
 *  LT1 không chọn gì → null (tìm như cũ)   LT2 chỉ thay "params" ở lượt tìm đầu, trang sau (continuation) giữ nguyên
 *  LT3 mã chỉ gắn với luồng đang tìm (ThreadLocal) → các việc YouTube khác chạy song song không bị ảnh hưởng
 */
object LocTim {
    private val dangDung = ThreadLocal<String?>()
    fun dat(sp: String?) = dangDung.set(sp)

    // số trường trong khối "lọc" (theo youtube.com)
    private val DAC = mapOf("hd" to 4, "phude" to 5, "cc" to 6, "3d" to 7, "truc" to 8, "4k" to 14, "360" to 15, "vitri" to 23, "hdr" to 25, "vr180" to 26)

    private fun varint(v: Int, ra: java.io.ByteArrayOutputStream) {
        var x = v
        while (x >= 0x80) { ra.write((x and 0x7F) or 0x80); x = x ushr 7 }
        ra.write(x)
    }
    private fun truong(so: Int, gt: Int, ra: java.io.ByteArrayOutputStream) { varint(so shl 3, ra); varint(gt, ra) }

    /** loc: {uu:0..3, ngay:0..5, loai:0..3, dai:0..3, dac:[...]}. Trả mã sp hoặc null. */
    fun ma(loc: Map<String, Any?>?): String? {
        if (loc == null) return null
        val uu = (loc["uu"] as? Number)?.toInt() ?: 0          // 0 liên quan, 1 ngày tải lên, 2 lượt xem, 3 xếp hạng
        val ngay = (loc["ngay"] as? Number)?.toInt() ?: 0      // 0 mọi lúc, 1 hôm nay, 2 tuần, 3 tháng, 4 năm
        val loai = (loc["loai"] as? Number)?.toInt() ?: 0      // 0 tất cả, 1 video, 2 kênh, 3 danh sách phát
        val dai = (loc["dai"] as? Number)?.toInt() ?: 0        // 0 bất kỳ, 1 ngắn, 2 vừa, 3 dài
        val dac = (loc["dac"] as? List<*>)?.mapNotNull { DAC[it as? String] } ?: emptyList()
        if (uu == 0 && ngay == 0 && loai == 0 && dai == 0 && dac.isEmpty()) return null
        val loc2 = java.io.ByteArrayOutputStream()
        if (ngay > 0) truong(1, ngay + 1, loc2)                 // 2 hôm nay, 3 tuần, 4 tháng, 5 năm
        if (loai > 0) truong(2, loai, loc2)                     // 1 video, 2 kênh, 3 danh sách phát
        if (dai > 0) truong(3, when (dai) { 1 -> 1; 2 -> 3; else -> 2 }, loc2)   // 1 ngắn, 3 vừa, 2 dài
        for (f in dac.sorted()) truong(f, 1, loc2)
        val ra = java.io.ByteArrayOutputStream()
        if (uu > 0) truong(1, when (uu) { 1 -> 2; 2 -> 3; else -> 1 }, ra)       // 2 ngày tải lên, 3 lượt xem, 1 xếp hạng
        val b = loc2.toByteArray()
        if (b.isNotEmpty()) { varint((2 shl 3) or 2, ra); varint(b.size, ra); ra.write(b) }
        return base64(ra.toByteArray()).replace("=", "%3D")
    }

    private const val BANG = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
    /** base64 thường (tự viết: chạy được cả trong bài kiểm tra máy tính, mọi bản Android). */
    fun base64(b: ByteArray): String {
        val sb = StringBuilder()
        var i = 0
        while (i < b.size) {
            val n = b.size - i
            val x = ((b[i].toInt() and 0xFF) shl 16) or ((if (n > 1) b[i + 1].toInt() and 0xFF else 0) shl 8) or (if (n > 2) b[i + 2].toInt() and 0xFF else 0)
            sb.append(BANG[(x shr 18) and 63]).append(BANG[(x shr 12) and 63])
            sb.append(if (n > 1) BANG[(x shr 6) and 63] else '=').append(if (n > 2) BANG[x and 63] else '=')
            i += 3
        }
        return sb.toString()
    }

    /** Gọi trong Downloader: lượt tìm đầu (không có "continuation") → thay params bằng mã lọc. */
    fun sua(url: String, than: ByteArray?): ByteArray? {
        val sp = dangDung.get() ?: return than
        if (than == null || !url.contains("/youtubei/v1/search")) return than
        val chu = String(than, Charsets.UTF_8)
        if (chu.contains("\"continuation\"")) return than
        return try {
            org.json.JSONObject(chu).put("params", sp).toString().toByteArray(Charsets.UTF_8)
        } catch (e: Exception) { than }
    }
}
