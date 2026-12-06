package com.dichsongngu.dich_song_ngu

import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

/** HỘP ĐEN phía lõi. Bản phát hành: giao diện gọi "tatNhatKy" lúc mở app → BAT = false, không ghi gì. */
object NhatKy {
    @Volatile var BAT = true
    @Synchronized fun tat() { BAT = false; dong.clear() }
    private const val TOI_DA = 400
    private val dong = ArrayDeque<String>()
    private val gio = SimpleDateFormat("HH:mm:ss.SSS", Locale.US)

    @Synchronized
    fun ghi(loai: String, s: String) {
        if (!BAT) return
        dong.addLast("${gio.format(Date())} [$loai] $s")
        while (dong.size > TOI_DA) dong.removeFirst()
        if (raLogcat) try { android.util.Log.d("DichSongNgu", "[$loai] $s") } catch (_: Throwable) {}   // Q4: chỉ bản thử mới ra Logcat; hộp đen vẫn giữ
    }

    /** Q4: bản phát hành không ghi ra Logcat (MainActivity đặt theo cờ debuggable). */
    @Volatile var raLogcat = false

    /** Q1: bắt crash một lần duy nhất; ghi hộp đen rồi chuyển cho bộ xử lý gốc để app đóng hẳn, không treo. */
    @Volatile private var daBatCrash = false
    @Synchronized fun datBatCrash() {
        if (daBatCrash) return
        daBatCrash = true
        val goc = Thread.getDefaultUncaughtExceptionHandler()
        Thread.setDefaultUncaughtExceptionHandler { t, e ->
            try { loi("Crash ở ${t.name}", e) } catch (_: Throwable) {}
            if (goc != null) goc.uncaughtException(t, e) else { android.os.Process.killProcess(android.os.Process.myPid()); kotlin.system.exitProcess(10) }
        }
    }

    fun tt(s: String) = ghi("TT", s)
    fun loi(s: String, e: Throwable? = null) =
        ghi("LOI", if (e == null) s else "$s: ${e.javaClass.simpleName} ${e.message}")

    /** Lỗi mạng: nếu do chính app dừng giữa chừng (bấm ✕) thì không phải lỗi → ghi TT. */
    fun loiMang(s: String, e: Throwable): Unit =
        if (laDoDung(e)) tt("$s: dừng giữa chừng (đã bấm dừng)") else loi(s, e)

    fun laDoDung(e: Throwable): Boolean = e is InterruptedException ||
        (e is java.io.InterruptedIOException && e !is java.net.SocketTimeoutException) ||
        (e.cause?.let { it !== e && laDoDung(it) } ?: false)

    @Synchronized
    fun noiDung(): String = dong.joinToString("\n")
}
