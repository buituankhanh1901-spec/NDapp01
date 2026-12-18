package com.dichsongngu.dich_song_ngu

import java.util.concurrent.ConcurrentHashMap

// 1.9.8 ĐỔI LINK NGAY TRONG LÕI KHI YOUTUBE TRẢ 403 (khựng phút đầu, A9).
// Trước đây: đoạn tải bị 403 → trình phát dừng hẳn → giao diện lấy luồng mới, mở lại từ đầu đoạn (G6, khựng ~1,4 giây).
// Giờ: đoạn bị 403 được tải lại bằng link mới cùng itag ngay ở chỗ tải; phần đã đệm vẫn phát nên người xem không thấy dừng.
//
// LỖI DỰ KIẾN (bài kiểm tra: test_kotlin/DoiLink403Test.kt; phần bọc trình phát ở NguonDoiLink.kt, mã DL…):
//  DL1 đoạn tải bị 403 → lấy link mới cùng itag (và cùng rãnh tiếng xtags), tải lại đúng đoạn đó
//  DL2 các đoạn sau dùng luôn link mới, không đợi 403 lần nữa
//  DL3 hình và tiếng cùng bị 403 → chỉ lấy thông tin video một lần trong 20 giây
//  DL4 lấy link mới lỗi / không có itag đó / link mới y như cũ → ném lại lỗi 403 cũ (giao diện xử lý như trước: G6)
//  DL5 mỗi video tối đa 20 lần lấy link mới (không lặp vô hạn khi YouTube chặn hẳn)

/** Phần tính toán (không đụng Android, kiểm được trên máy tính). [layDs]: lấy mới danh sách link luồng của video. */
class BoDoiLink(private val layDs: () -> List<String>, private val bayGio: () -> Long = System::currentTimeMillis) {
    private val doi = ConcurrentHashMap<String, String>()
    private var dsMoi: List<String>? = null
    private var luc = 0L
    var soLanLay = 0; private set

    /** DL2: link đã từng đổi → trả link mới nhất. */
    fun thay(url: String): String = doi[url] ?: url

    private fun thamSo(u: String, ten: String) = Regex("[?&]$ten=([^&]+)").find(u)?.groupValues?.get(1)

    /** DL1/DL3/DL4/DL5: link [cu] vừa bị 403 → link mới, hoặc null nếu không đổi được. */
    @Synchronized fun layMoi(cu: String): String? {
        val itag = thamSo(cu, "itag") ?: return null
        val t = bayGio()
        if (dsMoi == null || t - luc > 20_000) {                                   // DL3
            if (soLanLay >= 20) return null                                          // DL5
            soLanLay++
            dsMoi = try { layDs() } catch (e: Throwable) { NhatKy.tt("403 khi phát: lấy link mới lỗi ${e.javaClass.simpleName}"); null }
            luc = t
        }
        val ds = dsMoi?.filter { thamSo(it, "itag") == itag } ?: return null
        val xt = thamSo(cu, "xtags")
        val moi = (ds.firstOrNull { thamSo(it, "xtags") == xt } ?: ds.firstOrNull()) ?: return null
        if (moi == cu) return null                                                  // DL4
        for (k in doi.keys) if (doi[k] == cu) doi[k] = moi
        doi[cu] = moi
        NhatKy.tt("403 khi phát: đổi link itag $itag (lần $soLanLay), phát tiếp không dừng")
        return moi
    }
}
