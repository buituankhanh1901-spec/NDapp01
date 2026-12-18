package com.dichsongngu.dich_song_ngu

// 1.9.0 RIÊNG TƯ (người dùng chọn 16/12: MÃ HOÁ; quên PIN → mở bằng vân tay rồi đặt lại).
// Mỗi video được mã hoá AES-256-CTR bằng một khoá dữ liệu ngẫu nhiên; khoá dữ liệu được bọc bằng khoá trong Android Keystore
// (KhoKhoa) nên không rút ra khỏi máy được. CTR cho phép giải mã từ giữa file → tua được ngay, không phải giải cả file.
// LỖI DỰ KIẾN (bài kiểm tra: KetRiengTest cho phần thuần MaRieng):
//  KR1 giải mã từ vị trí bất kỳ (không tròn 16 byte) ra đúng byte gốc
//  KR2 mã PIN lưu dạng băm PBKDF2 + muối, không lưu PIN; so sánh thời gian không đổi
//  KR3 đang khoá → máy chủ nội bộ không trả video / ảnh Riêng tư
//  KR4 chép vào lỗi giữa chừng (đầy bộ nhớ, file hỏng) → xoá file dở, không để mục hỏng trong danh sách
//  KR5 Android 11+: xoá bản gốc phải hỏi người dùng (hộp thoại hệ thống); máy cũ không xoá được → báo "conGoc"
//  KR6 khoá Keystore mất (đặt lại máy) → báo "hongKhoa", không văng
//  KR7 không ghi tên file, đường dẫn Riêng tư vào hộp đen

import android.content.ContentValues
import android.content.Context
import android.graphics.Bitmap
import android.media.MediaMetadataRetriever
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.provider.MediaStore
import android.util.Base64
import org.json.JSONArray
import org.json.JSONObject
import java.io.File
import java.io.FileInputStream
import java.io.InputStream
import java.io.OutputStream
import java.math.BigInteger
import java.security.MessageDigest
import java.security.SecureRandom
import javax.crypto.Cipher
import javax.crypto.CipherInputStream
import javax.crypto.SecretKeyFactory
import javax.crypto.spec.IvParameterSpec
import javax.crypto.spec.PBEKeySpec
import javax.crypto.spec.SecretKeySpec

/** Phần thuần (chạy được trên máy tính để test). */
object MaRieng {
    val DAU = "NDR1".toByteArray()
    const val DAU_DAI = 4 + 16

    fun ngauNhien(n: Int) = ByteArray(n).also { SecureRandom().nextBytes(it) }

    /** Bộ mã hoá/giải mã CTR bắt đầu đúng ở khối chứa byte [vt]. */
    fun ctr(khoa: ByteArray, iv: ByteArray, vt: Long, che: Int): Cipher {
        val dem = BigInteger(1, iv).add(BigInteger.valueOf(vt / 16)).mod(BigInteger.ONE.shiftLeft(128))
        val b = dem.toByteArray().let { a -> ByteArray(16).also { o -> val s = maxOf(0, a.size - 16); System.arraycopy(a, s, o, 16 - (a.size - s), a.size - s) } }
        return Cipher.getInstance("AES/CTR/NoPadding").apply { init(che, SecretKeySpec(khoa, "AES"), IvParameterSpec(b)) }
    }

    fun maHoa(khoa: ByteArray, vao: InputStream, ra: OutputStream, tienDo: (Long) -> Unit = {}) {
        val iv = ngauNhien(16)
        ra.write(DAU); ra.write(iv)
        val c = ctr(khoa, iv, 0, Cipher.ENCRYPT_MODE)
        val dem = ByteArray(256 * 1024); var tong = 0L
        while (true) { val n = vao.read(dem); if (n < 0) break; ra.write(c.update(dem, 0, n)); tong += n; tienDo(tong) }
        c.doFinal()?.let { if (it.isNotEmpty()) ra.write(it) }
    }

    /** KR1: luồng đã giải mã bắt đầu từ byte gốc [vt]. */
    fun moGiai(khoa: ByteArray, f: File, vt: Long): InputStream {
        val v = FileInputStream(f)
        val dau = ByteArray(DAU_DAI); if (v.read(dau) != DAU_DAI || !dau.copyOfRange(0, 4).contentEquals(DAU)) { v.close(); throw IllegalStateException("file Riêng tư hỏng") }
        val iv = dau.copyOfRange(4, 20)
        val khoi = vt - vt % 16
        var bo = khoi; while (bo > 0) { val n = v.skip(bo); if (n <= 0) break; bo -= n }
        val ci = CipherInputStream(v, ctr(khoa, iv, khoi, Cipher.DECRYPT_MODE))
        var thua = vt - khoi; while (thua > 0) { val n = ci.read(); if (n < 0) break; thua-- }
        return ci
    }

    fun giaiHet(khoa: ByteArray, f: File): ByteArray = moGiai(khoa, f, 0).use { it.readBytes() }

    /** KR2 */
    fun bamPin(pin: String, muoi: ByteArray): ByteArray =
        SecretKeyFactory.getInstance("PBKDF2WithHmacSHA256").generateSecret(PBEKeySpec(pin.toCharArray(), muoi, 120_000, 256)).encoded
    fun dungPin(pin: String, muoi: ByteArray, bam: ByteArray) = MessageDigest.isEqual(bamPin(pin, muoi), bam)
}

object KetRieng {
    data class Muc(val id: String, val ten: String, val kichThuoc: Long, val ms: Long, val them: Long)
    @Volatile var mo = false; private set            // KR3
    @Volatile var tienDo = mapOf<String, Any?>()
    private fun tm(ctx: Context) = File(ctx.filesDir, "rieng").also { it.mkdirs() }
    private fun cd(ctx: Context) = ctx.getSharedPreferences("rieng", Context.MODE_PRIVATE)

    private var khoaNho: ByteArray? = null
    private fun khoa(ctx: Context): ByteArray {
        khoaNho?.let { return it }
        val p = cd(ctx)
        val boc = p.getString("khoa", null)
        val k = if (boc == null) MaRieng.ngauNhien(32).also { p.edit().putString("khoa", KhoKhoa.maHoa(Base64.encodeToString(it, Base64.NO_WRAP)) ?: throw IllegalStateException("hongKhoa")).commit() }
                else Base64.decode(KhoKhoa.giaiMa(boc) ?: throw IllegalStateException("hongKhoa"), Base64.NO_WRAP)     // KR6
        khoaNho = k; return k
    }

    // ---------- mã PIN ----------
    fun coPin(ctx: Context) = cd(ctx).contains("pin")
    fun datPin(ctx: Context, pin: String): Boolean {
        if (pin.length !in 4..8 || !pin.all { it.isDigit() }) return false
        if (coPin(ctx) && !mo) return false                                    // đổi PIN phải đang mở
        val muoi = MaRieng.ngauNhien(16)
        cd(ctx).edit().putString("pin", Base64.encodeToString(muoi, Base64.NO_WRAP) + ":" + Base64.encodeToString(MaRieng.bamPin(pin, muoi), Base64.NO_WRAP)).apply()
        khoa(ctx); mo = true
        return true
    }
    /** 1.9.7 (báo cáo quét T2): sai 5 lần → khoá 30 giây, đếm lưu trong máy (thoát màn / tắt app không xoá được). */
    fun choPin(ctx: Context): Long = (cd(ctx).getLong("khoaDen", 0) - System.currentTimeMillis()).coerceAtLeast(0)

    fun thuPin(ctx: Context, pin: String): Boolean {
        if (choPin(ctx) > 0) { NhatKy.tt("Riêng tư: đang tạm khoá vì sai mã nhiều lần"); return false }
        val s = cd(ctx).getString("pin", null) ?: return false
        val (a, b) = s.split(':').let { it[0] to it[1] }
        val ok = MaRieng.dungPin(pin, Base64.decode(a, Base64.NO_WRAP), Base64.decode(b, Base64.NO_WRAP))
        if (ok) { khoa(ctx); mo = true; cd(ctx).edit().putInt("sai", 0).apply() }
        else {
            val sai = cd(ctx).getInt("sai", 0) + 1
            if (sai >= 5) cd(ctx).edit().putInt("sai", 0).putLong("khoaDen", System.currentTimeMillis() + 30_000).apply()
            else cd(ctx).edit().putInt("sai", sai).apply()
        }
        NhatKy.tt(if (ok) "Riêng tư: mở bằng mã PIN" else "Riêng tư: sai mã PIN")
        return ok
    }
    /** Gọi sau khi vân tay đúng (MainActivity). */
    fun moBangVanTay(ctx: Context) { khoa(ctx); mo = true; NhatKy.tt("Riêng tư: mở bằng vân tay") }
    fun khoaLai() { mo = false; khoaNho = null; MayChu.boTheoDau("r/"); NhatKy.tt("Riêng tư: khoá lại") }   // 1.9.7 MC8

    // ---------- danh sách ----------
    private fun fMuc(ctx: Context) = File(tm(ctx), "muc.bin")
    @Synchronized fun ds(ctx: Context): List<Muc> {
        if (!mo) return emptyList()
        val f = fMuc(ctx); if (!f.exists()) return emptyList()
        return try {
            val a = JSONArray(String(MaRieng.giaiHet(khoa(ctx), f)))
            (0 until a.length()).map { val o = a.getJSONObject(it); Muc(o.getString("id"), o.getString("ten"), o.getLong("kt"), o.optLong("ms"), o.optLong("them")) }
        } catch (e: Throwable) { NhatKy.loi("Riêng tư: đọc danh sách", e); emptyList() }
    }
    @Synchronized private fun ghiDs(ctx: Context, ds: List<Muc>) {
        val a = JSONArray(); ds.forEach { a.put(JSONObject().put("id", it.id).put("ten", it.ten).put("kt", it.kichThuoc).put("ms", it.ms).put("them", it.them)) }
        val tam = File(tm(ctx), "muc.tam")
        tam.outputStream().use { MaRieng.maHoa(khoa(ctx), a.toString().byteInputStream(), it) }
        if (!tam.renameTo(fMuc(ctx))) { fMuc(ctx).delete(); tam.renameTo(fMuc(ctx)) }
    }
    fun dsMap(ctx: Context) = ds(ctx).map { mapOf("id" to it.id, "ten" to it.ten, "kt" to it.kichThuoc, "ms" to it.ms, "them" to it.them) }

    // ---------- đưa vào ----------
    /** Chép + mã hoá. Trả "ok", "conGoc" (chưa xoá được bản gốc), hoặc lỗi. [xoaGoc] = MainActivity mở hộp thoại xoá của hệ thống (KR5). */
    fun them(ctx: Context, uri: Uri, ten: String, xoaGoc: (Uri) -> Boolean): String {
        if (!mo) return "dangKhoa"
        val id = Base64.encodeToString(MaRieng.ngauNhien(9), Base64.URL_SAFE or Base64.NO_WRAP)
        val fv = File(tm(ctx), "$id.v"); val fa = File(tm(ctx), "$id.a")
        return try {
            val k = khoa(ctx)
            val kt = ctx.contentResolver.openFileDescriptor(uri, "r")?.use { it.statSize } ?: -1L
            tienDo = mapOf("dang" to true, "xong" to 0L, "tong" to kt)
            ctx.contentResolver.openInputStream(uri)!!.use { v -> fv.outputStream().buffered(1 shl 20).use { r -> MaRieng.maHoa(k, v, r) { n -> tienDo = mapOf("dang" to true, "xong" to n, "tong" to kt) } } }
            var ms = 0L
            try {
                MediaMetadataRetriever().apply {
                    setDataSource(ctx, uri)
                    ms = extractMetadata(MediaMetadataRetriever.METADATA_KEY_DURATION)?.toLongOrNull() ?: 0
                    getFrameAtTime(ms * 100L, MediaMetadataRetriever.OPTION_CLOSEST_SYNC)?.let { bm ->
                        val nho = Bitmap.createScaledBitmap(bm, 320, maxOf(1, 320 * bm.height / maxOf(1, bm.width)), true)
                        val o = java.io.ByteArrayOutputStream(); nho.compress(Bitmap.CompressFormat.JPEG, 82, o)
                        fa.outputStream().use { MaRieng.maHoa(k, o.toByteArray().inputStream(), it) }
                    }
                    release()
                }
            } catch (_: Throwable) {}
            ghiDs(ctx, ds(ctx) + Muc(id, ten, fv.length() - MaRieng.DAU_DAI, ms, System.currentTimeMillis()))
            NhatKy.tt("Riêng tư: đã cất 1 video (${fv.length() / 1_000_000} MB)")
            if (xoaGoc(uri)) "ok" else "conGoc"
        } catch (e: Throwable) {                                                          // KR4
            fv.delete(); fa.delete(); NhatKy.loi("Riêng tư: cất video", e); "loi:" + (e.message ?: "")
        } finally { tienDo = mapOf("dang" to false) }
    }

    // ---------- lấy ra / xoá ----------
    fun xoa(ctx: Context, id: String) { if (!mo) return; File(tm(ctx), "$id.v").delete(); File(tm(ctx), "$id.a").delete(); ghiDs(ctx, ds(ctx).filter { it.id != id }) }

    fun duaRa(ctx: Context, id: String): String {
        if (!mo) return "dangKhoa"
        val m = ds(ctx).firstOrNull { it.id == id } ?: return "khongCo"
        return try {
            val cv = ContentValues().apply {
                put(MediaStore.MediaColumns.DISPLAY_NAME, m.ten); put(MediaStore.MediaColumns.MIME_TYPE, mime(m.ten))
                if (Build.VERSION.SDK_INT >= 29) { put(MediaStore.MediaColumns.RELATIVE_PATH, Environment.DIRECTORY_MOVIES + "/NgheDich01"); put(MediaStore.MediaColumns.IS_PENDING, 1) }
            }
            val r = ctx.contentResolver
            val u = r.insert(MediaStore.Video.Media.EXTERNAL_CONTENT_URI, cv) ?: return "loi"
            try {
                r.openOutputStream(u)!!.use { o -> MaRieng.moGiai(khoa(ctx), File(tm(ctx), "$id.v"), 0).use { it.copyTo(o, 256 * 1024) } }
                if (Build.VERSION.SDK_INT >= 29) r.update(u, ContentValues().apply { put(MediaStore.MediaColumns.IS_PENDING, 0) }, null, null)
            } catch (e: Throwable) { r.delete(u, null, null); throw e }
            xoa(ctx, id); "ok"
        } catch (e: Throwable) { NhatKy.loi("Riêng tư: đưa ra", e); "loi" }
    }

    fun mime(ten: String) = when (ten.substringAfterLast('.', "").lowercase()) {
        "mkv" -> "video/x-matroska"; "webm" -> "video/webm"; "avi" -> "video/x-msvideo"; "mov" -> "video/quicktime"; "ts" -> "video/mp2t"; "3gp" -> "video/3gpp"
        else -> "video/mp4"
    }

    // ---------- phát (qua máy chủ nội bộ) ----------
    fun nguonVideo(ctx: Context, id: String): NguonPhat? {
        if (!mo) return null                                                                     // KR3
        val f = File(tm(ctx), "$id.v"); if (!f.exists()) return null
        val ten = ds(ctx).firstOrNull { it.id == id }?.ten ?: "video.mp4"
        val k = khoa(ctx)
        return object : NguonPhat {
            override val kichThuoc = f.length() - MaRieng.DAU_DAI
            override val mime = mime(ten)
            override fun mo(tu: Long) = MaRieng.moGiai(k, f, tu)
        }
    }
    fun nguonAnh(ctx: Context, id: String): NguonPhat? {
        if (!mo) return null
        val f = File(tm(ctx), "$id.a"); if (!f.exists()) return null
        val b = MaRieng.giaiHet(khoa(ctx), f)
        return object : NguonPhat { override val kichThuoc = b.size.toLong(); override val mime = "image/jpeg"; override fun mo(tu: Long) = b.inputStream().also { it.skip(tu) } }
    }
}
