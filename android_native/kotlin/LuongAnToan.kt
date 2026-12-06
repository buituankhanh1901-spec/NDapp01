package com.dichsongngu.dich_song_ngu

/** Soát code 1.7.3.8: luồng phụ có bắt lỗi. Lỗi trong luồng phụ không bắt sẽ làm VĂNG CẢ APP trên Android;
 *  dùng hàm này thay cho Thread { } — lỗi được ghi vào hộp đen thay vì văng. */
fun luongAnToan(ten: String, viec: () -> Unit): Thread = Thread {
    try { viec() } catch (e: Throwable) { NhatKy.loi(ten, e) }
}
