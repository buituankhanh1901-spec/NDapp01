package com.dichsongngu.dich_song_ngu

import android.content.Context
import com.google.mlkit.common.model.DownloadConditions
import com.google.mlkit.nl.translate.TranslateLanguage
import com.google.mlkit.nl.translate.Translation
import com.google.mlkit.nl.translate.TranslatorOptions
import java.io.File
import java.net.HttpURLConnection
import java.net.URL
import java.util.zip.ZipInputStream

/** Tải và quản lý mô hình: Vosk (nhận giọng, mã nguồn mở) + ML Kit (dịch offline). */
object MoHinh {
    private const val NGUON_VOSK = "https://alphacephei.com/vosk/models/"

    @Volatile var dangTai = false
    @Volatile var phanTram = 0
    @Volatile var loi = ""

    fun thuMucVosk(ctx: Context, ten: String) = File(ctx.filesDir, "vosk/$ten")
    fun daCoVosk(ctx: Context, ten: String) = File(thuMucVosk(ctx, ten), ".xong").exists()

    private fun khoaDich(goc: String, dich: String) = "mlkit_${goc}_$dich"
    fun daCoDich(ctx: Context, goc: String, dich: String): Boolean =
        goc == dich || ctx.getSharedPreferences("mo_hinh", 0).getBoolean(khoaDich(goc, dich), false)

    fun trangThai(ctx: Context, vosk: String, goc: String, dich: String): Map<String, Any> = mapOf(
        "daCo" to (daCoVosk(ctx, vosk) && daCoDich(ctx, goc, dich)),
        "dangTai" to dangTai,
        "phanTram" to phanTram,
        "loi" to loi,
    )

    fun taoBoDich(goc: String, dich: String) = Translation.getClient(
        TranslatorOptions.Builder()
            .setSourceLanguage(TranslateLanguage.fromLanguageTag(goc) ?: TranslateLanguage.ENGLISH)
            .setTargetLanguage(TranslateLanguage.fromLanguageTag(dich) ?: TranslateLanguage.VIETNAMESE)
            .build()
    )

    /** Giữ lượt tải (cả tai lẫn taiChiVosk dùng chung, tránh hai lượt chạy cùng lúc). */
    @Synchronized private fun giuLuot(): Boolean { if (dangTai) return false; dangTai = true; return true }

    fun tai(ctx: Context, vosk: String, goc: String, dich: String) {
        if (!giuLuot()) return
        phanTram = 0; loi = ""
        val app = ctx.applicationContext
        Thread {
            try {
                if (!daCoVosk(app, vosk)) taiVosk(app, vosk)
                phanTram = 90
                if (!daCoDich(app, goc, dich)) {
                    NhatKy.tt("Tải bộ dịch ML Kit $goc→$dich")
                    var bd: com.google.mlkit.nl.translate.Translator? = null
                    val coBd = java.util.concurrent.CountDownLatch(1)
                    android.os.Handler(android.os.Looper.getMainLooper()).post { try { bd = taoBoDich(goc, dich) } finally { coBd.countDown() } }
                    coBd.await()
                    val bdich = bd ?: throw Exception("Không tạo được bộ dịch")
                    // 1.6.14 Q2: CountDownLatch không mất tín hiệu khi tải xong ngay (wait/notify cũ có thể kẹt 10 phút)
                    val xong = java.util.concurrent.CountDownLatch(1)
                    val ok = java.util.concurrent.atomic.AtomicBoolean(false)
                    bdich.downloadModelIfNeeded(DownloadConditions.Builder().build())
                        .addOnSuccessListener { ok.set(true); xong.countDown() }
                        .addOnFailureListener { e -> loi = "Tải bộ dịch lỗi: ${e.message}"; NhatKy.loi("ML Kit", e); xong.countDown() }
                    if (!xong.await(10, java.util.concurrent.TimeUnit.MINUTES)) loi = "Tải bộ dịch quá lâu. Kiểm tra mạng rồi bấm Tải lại."
                    bdich.close()
                    if (ok.get()) app.getSharedPreferences("mo_hinh", 0).edit().putBoolean(khoaDich(goc, dich), true).apply()
                }
                if (loi.isEmpty()) { phanTram = 100; NhatKy.tt("Tải mô hình xong") }
            } catch (e: Throwable) {
                loi = "Tải lỗi: ${e.message ?: e.javaClass.simpleName}. Kiểm tra mạng rồi bấm Tải lại."
                NhatKy.loi("Tải mô hình", e)
            } finally {
                dangTai = false
            }
        }.start()
    }

    /** 1.7.8: chỉ tải gói nghe Vosk (live nghe trên máy không cần bộ dịch ML Kit). */
    fun taiChiVosk(ctx: Context, vosk: String, xong: () -> Unit) {
        val app = ctx.applicationContext
        Thread {
            // 1.7.8 lỗi 5: đang có lượt tải khác thì chờ nó xong rồi làm tiếp, không lặng lẽ bỏ yêu cầu
            if (!LuotTai.cho(giu = { giuLuot() })) { loi = "Đang tải gói khác quá lâu. Bấm Tải lại sau."; NhatKy.tt("Tải gói nghe: chờ lượt quá lâu"); return@Thread }
            phanTram = 0; loi = ""
            try { if (!daCoVosk(app, vosk)) taiVosk(app, vosk); phanTram = 100; xong() }
            catch (e: Throwable) { loi = "Tải lỗi: ${e.message ?: e.javaClass.simpleName}"; NhatKy.loi("Tải gói nghe", e) }
            finally { dangTai = false }
        }.start()
    }

    private fun taiVosk(ctx: Context, ten: String) {
        NhatKy.tt("Tải Vosk $ten")
        val zip = File(ctx.filesDir, "$ten.zip.dang_tai")
        TaiFile.tai("$NGUON_VOSK$ten.zip", zip,
            capNhat = { da, tong -> phanTram = (da * 80 / tong.coerceAtLeast(1)).toInt() },
            ghi = { NhatKy.tt(it) })
        val da = zip.length()
        NhatKy.tt("Tải xong ${da / 1_000_000} MB, giải nén")
        val dich = thuMucVosk(ctx, ten)
        dich.deleteRecursively(); dich.mkdirs()
        val goc = dich.canonicalPath
        ZipInputStream(zip.inputStream().buffered()).use { z ->
            while (true) {
                val m = z.nextEntry ?: break
                val ten2 = m.name.substringAfter('/', "")   // bỏ thư mục ngoài cùng trong zip
                if (ten2.isEmpty()) continue
                val f = File(dich, ten2)
                if (!f.canonicalPath.startsWith(goc + File.separator)) continue   // chống zip-slip (1.6.14 Q3: thêm dấu phân cách, chặn "model-khac/")
                if (m.isDirectory) f.mkdirs() else { f.parentFile?.mkdirs(); f.outputStream().use { z.copyTo(it) } }
            }
        }
        zip.delete()
        phanTram = 85
        File(dich, ".xong").writeText("ok")
    }
}

/** 1.7.8 lỗi 5: chờ tới lượt tải. giu() = thử giữ lượt (true = được). Thuần → có bài kiểm tra. */
object LuotTai {
    fun cho(giu: () -> Boolean, toiDaMs: Long = 30 * 60_000L, ngu: (Long) -> Unit = { Thread.sleep(it) },
            bayGio: () -> Long = { System.currentTimeMillis() }): Boolean {
        val bd = bayGio()
        while (!giu()) {
            if (bayGio() - bd >= toiDaMs) return false
            ngu(500)
        }
        return true
    }
}
