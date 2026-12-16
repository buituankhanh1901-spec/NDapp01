package com.dichsongngu.dich_song_ngu

// 1.9.1 GHÉP HÌNH + TIẾNG THÀNH MỘT LUỒNG MPEG-TS cho TV DLNA (Samsung, LG...).
// Máy chủ video tách riêng hình (H.264) và tiếng (AAC); TV DLNA chỉ nhận một file liền → ghép lại ngay khi phát,
// KHÔNG mã hoá lại (nhẹ, máy yếu chạy được) → TV xem được tới 1080p thay vì 360p.
// LỖI DỰ KIẾN (bài kiểm tra: TsGhepTest cho phần thuần):
//  TS1 mỗi gói đúng 188 byte, bắt đầu 0x47; bộ đếm liên tục (continuity) tăng đúng theo từng PID
//  TS2 H.264 trong MP4 (độ dài 4 byte trước mỗi NAL) → dạng Annex-B (00 00 00 01); khung khoá có SPS/PPS phía trước
//  TS3 AAC thêm đầu ADTS 7 byte đúng loại / tần số / số kênh
//  TS4 hình có khung B (thứ tự giải mã ≠ thứ tự hiện): DTS tăng dần và không lớn hơn PTS
//  TS5 PAT / PMT lặp lại mỗi ~0,5 giây (TV bắt đầu đọc giữa chừng vẫn hiểu)
//  TS6 TV ngắt kết nối → dừng đọc máy chủ video, giải phóng

import android.media.MediaExtractor
import android.media.MediaFormat
import java.io.ByteArrayOutputStream
import java.io.InputStream
import java.io.PipedInputStream
import java.io.PipedOutputStream
import java.nio.ByteBuffer
import java.util.PriorityQueue

/** Phần thuần để test. */
object TsThuan {
    const val PID_PMT = 0x1000
    const val PID_HINH = 0x100
    const val PID_TIENG = 0x101

    private fun crc32(b: ByteArray, tu: Int, den: Int): Int {
        var c = -1
        for (i in tu until den) {
            c = c xor ((b[i].toInt() and 0xff) shl 24)
            repeat(8) { c = if (c < 0) (c shl 1) xor 0x04C11DB7 else c shl 1 }
        }
        return c
    }

    /** Bảng PAT hoặc PMT trong một gói 188 byte. */
    fun goiBang(pid: Int, bang: ByteArray, dem: Int): ByteArray {
        val g = ByteArray(188) { 0xff.toByte() }
        g[0] = 0x47; g[1] = (0x40 or (pid shr 8)).toByte(); g[2] = pid.toByte(); g[3] = (0x10 or (dem and 15)).toByte(); g[4] = 0
        System.arraycopy(bang, 0, g, 5, bang.size)
        return g
    }

    fun pat(): ByteArray {
        val b = byteArrayOf(0x00, 0xB0.toByte(), 13, 0, 1, 0xC1.toByte(), 0, 0, 0, 1, (0xE0 or (PID_PMT shr 8)).toByte(), PID_PMT.toByte(), 0, 0, 0, 0)
        val c = crc32(b, 0, 12); b[12] = (c ushr 24).toByte(); b[13] = (c ushr 16).toByte(); b[14] = (c ushr 8).toByte(); b[15] = c.toByte()
        return b
    }

    fun pmt(): ByteArray {
        val b = byteArrayOf(0x02, 0xB0.toByte(), 23, 0, 1, 0xC1.toByte(), 0, 0,
            (0xE0 or (PID_HINH shr 8)).toByte(), PID_HINH.toByte(), 0xF0.toByte(), 0,
            0x1B, (0xE0 or (PID_HINH shr 8)).toByte(), PID_HINH.toByte(), 0xF0.toByte(), 0,     // H.264
            0x0F, (0xE0 or (PID_TIENG shr 8)).toByte(), PID_TIENG.toByte(), 0xF0.toByte(), 0,  // AAC (ADTS)
            0, 0, 0, 0)
        val n = b.size - 4; val c = crc32(b, 0, n)
        b[n] = (c ushr 24).toByte(); b[n + 1] = (c ushr 16).toByte(); b[n + 2] = (c ushr 8).toByte(); b[n + 3] = c.toByte()
        return b
    }

    private fun ghiTs(o: ByteArrayOutputStream, dau: Int, ts: Long) {
        o.write((dau shl 4) or (((ts shr 30) and 7).toInt() shl 1) or 1)
        o.write(((ts shr 22) and 0xff).toInt()); o.write(((((ts shr 15) and 0x7f).toInt()) shl 1) or 1)
        o.write(((ts shr 7) and 0xff).toInt()); o.write((((ts and 0x7f).toInt()) shl 1) or 1)
    }

    /** PES: tiêu đề + dữ liệu. pts/dts theo 90 kHz. */
    fun pes(maLuong: Int, du: ByteArray, pts: Long, dts: Long?): ByteArray {
        val o = ByteArrayOutputStream()
        o.write(0); o.write(0); o.write(1); o.write(maLuong)
        val dauDai = if (dts != null) 10 else 5
        val dai = 3 + dauDai + du.size
        if (maLuong == 0xE0 || dai > 0xffff) { o.write(0); o.write(0) } else { o.write(dai shr 8); o.write(dai and 0xff) }
        o.write(0x80); o.write(if (dts != null) 0xC0 else 0x80); o.write(dauDai)
        if (dts != null) { ghiTs(o, 3, pts); ghiTs(o, 1, dts) } else ghiTs(o, 2, pts)
        o.write(du)
        return o.toByteArray()
    }

    /** TS1: cắt PES thành các gói 188 byte; gói đầu có PCR (gốc 90 kHz) nếu [pcr] != null. Trả bộ đếm mới. */
    fun catGoi(pid: Int, pesB: ByteArray, demVao: Int, pcr: Long?, ra: (ByteArray) -> Unit): Int {
        var dem = demVao; var i = 0; var dau = true
        while (i < pesB.size) {
            val g = ByteArray(188)
            g[0] = 0x47; g[1] = ((if (dau) 0x40 else 0) or (pid shr 8)).toByte(); g[2] = pid.toByte()
            var vt = 4
            val conLai = pesB.size - i
            val canAf = (dau && pcr != null)
            var choDu = 184 - (if (canAf) 8 else 0)
            if (canAf || conLai < choDu) {
                val dl = 184 - minOf(conLai, choDu)          // độ dài vùng thích nghi gồm cả byte độ dài
                g[3] = (0x30 or (dem and 15)).toByte()
                g[vt++] = (dl - 1).toByte()
                if (dl > 1) {
                    g[vt++] = if (canAf) 0x10 else 0x00
                    var dung = 2
                    if (canAf) {
                        val b = pcr!!
                        g[vt++] = (b shr 25).toByte(); g[vt++] = (b shr 17).toByte(); g[vt++] = (b shr 9).toByte(); g[vt++] = (b shr 1).toByte()
                        g[vt++] = (((b and 1).toInt() shl 7) or 0x7e).toByte(); g[vt++] = 0
                        dung += 6
                    }
                    while (dung < dl) { g[vt++] = 0xff.toByte(); dung++ }
                }
                choDu = 188 - vt
            } else g[3] = (0x10 or (dem and 15)).toByte()
            val n = minOf(choDu, conLai)
            System.arraycopy(pesB, i, g, vt, n); i += n
            ra(g); dem = (dem + 1) and 15; dau = false
        }
        return dem
    }

    /** TS2: AVCC (độ dài 4 byte) → Annex-B; khung khoá chèn SPS/PPS. */
    fun annexB(avcc: ByteArray, n: Int, khoa: Boolean, spsPps: ByteArray): ByteArray {
        val o = ByteArrayOutputStream(n + spsPps.size + 32)
        o.write(byteArrayOf(0, 0, 0, 1, 9, 0xF0.toByte()))          // AUD
        if (khoa) o.write(spsPps)
        var i = 0
        while (i + 4 <= n) {
            val d = ((avcc[i].toInt() and 0xff) shl 24) or ((avcc[i + 1].toInt() and 0xff) shl 16) or ((avcc[i + 2].toInt() and 0xff) shl 8) or (avcc[i + 3].toInt() and 0xff)
            i += 4; if (d <= 0 || i + d > n) break
            o.write(byteArrayOf(0, 0, 0, 1)); o.write(avcc, i, d); i += d
        }
        return o.toByteArray()
    }

    /** csd-0/csd-1 của MediaFormat (đã có mã bắt đầu 00 00 00 01) → nối lại. */
    fun spsPps(csd0: ByteArray?, csd1: ByteArray?): ByteArray {
        fun moc(b: ByteArray?) = when { b == null -> ByteArray(0); b.size >= 4 && b[0].toInt() == 0 && b[1].toInt() == 0 && (b[2].toInt() == 1 || (b[2].toInt() == 0 && b[3].toInt() == 1)) -> b; else -> byteArrayOf(0, 0, 0, 1) + b }
        return moc(csd0) + moc(csd1)
    }

    /** TS3: đầu ADTS. loai: 2 = AAC-LC; tanSoIdx theo bảng chuẩn. */
    fun adts(dai: Int, loai: Int, tanSoIdx: Int, kenh: Int): ByteArray {
        val n = dai + 7
        return byteArrayOf(0xFF.toByte(), 0xF1.toByte(), (((loai - 1) shl 6) or (tanSoIdx shl 2) or (kenh shr 2)).toByte(),
            (((kenh and 3) shl 6) or (n shr 11)).toByte(), ((n shr 3) and 0xff).toByte(), (((n and 7) shl 5) or 0x1F).toByte(), 0xFC.toByte())
    }
    fun chiSoTanSo(hz: Int): Int = intArrayOf(96000, 88200, 64000, 48000, 44100, 32000, 24000, 22050, 16000, 12000, 11025, 8000, 7350).indexOf(hz).let { if (it < 0) 4 else it }

    /** TS4: ước DTS theo thứ tự giải mã từ PTS (đệm [cua] khung để sắp xếp). */
    class UocDts(private val cua: Int = 6, private val lui: Long = 2 * 3003) {
        private val pq = PriorityQueue<Long>(); private val cho = ArrayDeque<Long>()
        private var cuoi = Long.MIN_VALUE
        /** Đưa PTS vào; trả danh sách (pts, dts) đã xác định được theo đúng thứ tự vào. */
        fun dua(pts: Long): List<Pair<Long, Long>> { pq.add(pts); cho.addLast(pts); return lay(cua) }
        fun xa(): List<Pair<Long, Long>> = lay(0)
        private fun lay(giu: Int): List<Pair<Long, Long>> {
            val kq = ArrayList<Pair<Long, Long>>()
            while (cho.size > giu) {
                val p = cho.removeFirst(); var d = pq.poll() - lui
                if (d <= cuoi) d = cuoi + 1
                if (d > p) d = p
                cuoi = d; kq += p to d
            }
            return kq
        }
    }
}

/** Ghép thật (dùng MediaExtractor của Android đọc thẳng từ máy chủ video). */
class TsGhep(private val linkHinh: String, private val linkTieng: String, private val tuMs: Long, private val dauHttp: Map<String, String>) {
    fun mo(): InputStream {
        val vao = PipedInputStream(1 shl 20); val ra = PipedOutputStream(vao)
        Thread({
            try { chay(ra) } catch (_: java.io.IOException) {                                     // TS6
            } catch (e: Throwable) { NhatKy.loi("Ghép TS cho TV", e) }
            finally { try { ra.close() } catch (_: Throwable) {} }
        }, "ghep-ts").start()
        return vao
    }

    private fun chay(ra: java.io.OutputStream) {
        val eh = MediaExtractor().apply { setDataSource(linkHinh, dauHttp) }
        val et = MediaExtractor().apply { setDataSource(linkTieng, dauHttp) }
        try {
            val ih = (0 until eh.trackCount).first { eh.getTrackFormat(it).getString(MediaFormat.KEY_MIME)?.startsWith("video/") == true }
            val it2 = (0 until et.trackCount).first { et.getTrackFormat(it).getString(MediaFormat.KEY_MIME)?.startsWith("audio/") == true }
            eh.selectTrack(ih); et.selectTrack(it2)
            val fh = eh.getTrackFormat(ih); val ft = et.getTrackFormat(it2)
            val sp = TsThuan.spsPps(fh.getByteBuffer("csd-0")?.let { b -> ByteArray(b.remaining()).also { b.duplicate().get(it) } },
                fh.getByteBuffer("csd-1")?.let { b -> ByteArray(b.remaining()).also { b.duplicate().get(it) } })
            val hz = ft.getInteger(MediaFormat.KEY_SAMPLE_RATE); val kenh = ft.getInteger(MediaFormat.KEY_CHANNEL_COUNT)
            eh.seekTo(tuMs * 1000, MediaExtractor.SEEK_TO_PREVIOUS_SYNC)
            et.seekTo(eh.sampleTime.coerceAtLeast(0), MediaExtractor.SEEK_TO_CLOSEST_SYNC)
            val goc = eh.sampleTime.coerceAtLeast(0)                                                    // giờ 0 của luồng TS
            val dem = intArrayOf(0, 0, 0, 0)                                                            // pat, pmt, hình, tiếng
            var lanBang = -1L
            val uoc = TsThuan.UocDts()
            val choHinh = ArrayDeque<Pair<Long, ByteArray>>()                                           // pts → dữ liệu đã đổi Annex-B
            val bo = ByteBuffer.allocate(4 shl 20)
            fun ghi(g: ByteArray) = ra.write(g)
            fun bang(t: Long) {
                if (lanBang >= 0 && t - lanBang < 45_000) return                                       // TS5 (~0,5 giây)
                lanBang = t
                ghi(TsThuan.goiBang(0, TsThuan.pat(), dem[0])); dem[0] = (dem[0] + 1) and 15
                ghi(TsThuan.goiBang(TsThuan.PID_PMT, TsThuan.pmt(), dem[1])); dem[1] = (dem[1] + 1) and 15
            }
            fun xaHinh(ds: List<Pair<Long, Long>>) {
                for ((p, d) in ds) {
                    val du = choHinh.removeFirst().second
                    bang(d)
                    dem[2] = TsThuan.catGoi(TsThuan.PID_HINH, TsThuan.pes(0xE0, du, p + 63_000, d + 63_000), dem[2], d + 63_000 - 18_000) { ghi(it) }   // PCR (90 kHz) đi trước DTS 0,2 giây
                }
            }
            var conH = true; var conT = true
            while (conH || conT) {
                val th = if (conH) eh.sampleTime else Long.MAX_VALUE
                val tt = if (conT) et.sampleTime else Long.MAX_VALUE
                if (th < 0) { conH = false; continue }; if (tt < 0) { conT = false; continue }
                bo.clear()
                if (th <= tt) {
                    val n = eh.readSampleData(bo, 0); if (n < 0) { conH = false; continue }
                    val b = ByteArray(n); bo.get(b)
                    val khoa = eh.sampleFlags and MediaExtractor.SAMPLE_FLAG_SYNC != 0
                    val pts = (th - goc) * 9 / 100
                    choHinh.addLast(pts to TsThuan.annexB(b, n, khoa, sp))
                    xaHinh(uoc.dua(pts)); eh.advance()
                } else {
                    val n = et.readSampleData(bo, 0); if (n < 0) { conT = false; continue }
                    val b = ByteArray(n); bo.get(b)
                    val pts = (tt - goc).coerceAtLeast(0) * 9 / 100
                    bang(pts)
                    val du = TsThuan.adts(n, 2, TsThuan.chiSoTanSo(hz), kenh) + b
                    dem[3] = TsThuan.catGoi(TsThuan.PID_TIENG, TsThuan.pes(0xC0, du, pts + 63_000, null), dem[3], null) { ghi(it) }
                    et.advance()
                }
            }
            xaHinh(uoc.xa())
            ra.flush()
        } finally { eh.release(); et.release() }
    }
}
