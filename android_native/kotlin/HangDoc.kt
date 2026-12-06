package com.dichsongngu.dich_song_ngu

/** Hàng chờ đọc: đang đọc 1 câu + chờ tối đa 1 câu. Câu mới đến khi đang bận sẽ THAY câu chờ cũ,
 *  để giọng đọc không bị tụt lại sau video. Logic thuần, có bài kiểm tra. */
class HangDoc<T> {
    var dangDoc: T? = null; private set
    var cho: T? = null; private set
    var daBo = 0; private set

    /** Trả về câu cần đọc ngay, hoặc null nếu phải chờ. */
    fun them(cau: T): T? {
        if (cau == null || (cau is String && cau.isBlank())) return null
        if (dangDoc == null) { dangDoc = cau; return cau }
        if (cho != null) daBo++
        cho = cau
        return null
    }

    /** Đọc xong một câu: trả về câu tiếp theo (đọc nhanh hơn để đuổi kịp) hoặc null nếu hết. */
    fun xong(): T? { dangDoc = cho; cho = null; return dangDoc }

    fun xoa() { dangDoc = null; cho = null }
}

/** LƯỢT ĐỌC (1.6.1): mỗi lần tắt loa là sang lượt mới. Câu đang tạo giọng / đang chờ phát thuộc lượt cũ
 *  thì bỏ, không phát nữa → bật loa lại không bị 2 câu đọc chồng lên nhau. Logic thuần, có bài kiểm tra. */
class LuotDoc {
    @Volatile var hienTai = 0; private set
    fun huy() { hienTai++ }
    fun conHieuLuc(luot: Int) = luot == hienTai
}
