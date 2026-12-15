@file:OptIn(androidx.media3.common.util.UnstableApi::class)

package com.dichsongngu.dich_song_ngu

// 1.8.0 CHỈNH LỆCH TIẾNG (mẫu đã duyệt RQYo1AwCkEXRzQHBfG9F5x, màn 3).
// Đồng hồ của trình phát chạy theo số mẫu âm thanh đã phát ra. Chèn khoảng lặng thì đồng hồ (và hình) đi trước tiếng → tiếng chậm lại;
// bỏ bớt mẫu thì tiếng sớm hơn. Hay dùng nhất khi tai nghe Bluetooth bị trễ.
//
// LỖI DỰ KIẾN (bài kiểm tra: LechTiengTest):
//  LT1 đổi độ lệch giữa chừng → chỉ chèn / bỏ phần CHÊNH, không giật lại từ đầu
//  LT2 tua (flush) → đặt lại đúng độ lệch đang chọn từ đầu đoạn mới
//  LT3 số byte luôn tròn khung mẫu (không lệch kênh trái/phải, không rè)
//  LT4 giới hạn ±2 giây
//  LT5 định dạng không phải PCM 16 bit → không đụng tới tiếng

import androidx.media3.common.C
import androidx.media3.common.audio.AudioProcessor
import androidx.media3.common.audio.BaseAudioProcessor
import java.nio.ByteBuffer

/** Phần tính toán thuần (không cần Android) để test. */
class MayLech {
    var ms = 0; private set
    var choByte = 0L; private set   // còn phải chèn bao nhiêu byte lặng
    var boByte = 0L; private set    // còn phải bỏ bao nhiêu byte
    private var khung = 4; private var tanSo = 44100

    fun dinhDang(khungByte: Int, tanSoMau: Int) { khung = khungByte.coerceAtLeast(1); tanSo = tanSoMau.coerceAtLeast(1) }

    private fun byteCua(msX: Int): Long = (msX.toLong() * tanSo / 1000) * khung        // LT3

    /** LT1 */
    fun doi(msMoi: Int) {
        val m = msMoi.coerceIn(-GIOI_HAN, GIOI_HAN)                                       // LT4
        val chenh = byteCua(kotlin.math.abs(m - ms))
        if (m > ms) { val tru = minOf(boByte, chenh); boByte -= tru; choByte += chenh - tru }
        else if (m < ms) { val tru = minOf(choByte, chenh); choByte -= tru; boByte += chenh - tru }
        ms = m
    }

    /** LT2 */
    fun datLai() { choByte = if (ms > 0) byteCua(ms) else 0; boByte = if (ms < 0) byteCua(-ms) else 0 }

    fun daChen(n: Long) { choByte = (choByte - n).coerceAtLeast(0) }
    fun daBo(n: Long) { boByte = (boByte - n).coerceAtLeast(0) }

    companion object { const val GIOI_HAN = 2000 }
}

object LechTieng : BaseAudioProcessor() {
    val may = MayLech()
    @Volatile private var msCho = 0      // giao diện đặt từ luồng chính; áp vào ở luồng âm thanh
    fun dat(ms: Int) { msCho = ms.coerceIn(-MayLech.GIOI_HAN, MayLech.GIOI_HAN) }

    override fun onConfigure(f: AudioProcessor.AudioFormat): AudioProcessor.AudioFormat {
        if (f.encoding != C.ENCODING_PCM_16BIT) throw AudioProcessor.UnhandledAudioFormatException(f)   // LT5
        may.dinhDang(f.bytesPerFrame, f.sampleRate)
        return f
    }

    override fun queueInput(vao: ByteBuffer) {
        if (msCho != may.ms) may.doi(msCho)
        var con = vao.remaining().toLong()
        if (may.boByte > 0) {
            val bo = minOf(may.boByte, con).toInt()
            vao.position(vao.position() + bo); may.daBo(bo.toLong()); con -= bo
        }
        val chen = minOf(may.choByte, 512L * 1024).toInt()
        if (chen == 0 && con == 0L) return
        val ra = replaceOutputBuffer(chen + con.toInt())
        for (i in 0 until chen) ra.put(0)
        may.daChen(chen.toLong())
        ra.put(vao)
        ra.flip()
    }

    override fun onFlush() { if (msCho != may.ms) may.doi(msCho); may.datLai() }
    override fun onReset() { may.datLai() }
}
