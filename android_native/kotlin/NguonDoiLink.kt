package com.dichsongngu.dich_song_ngu

import android.net.Uri
import androidx.media3.common.util.UnstableApi
import androidx.media3.datasource.DataSource
import androidx.media3.datasource.DataSpec
import androidx.media3.datasource.HttpDataSource
import androidx.media3.datasource.TransferListener

// 1.9.8: bọc nguồn tải của trình phát bằng BoDoiLink (xem BoDoiLink.kt).

/** Bọc nguồn tải: đổi link theo [bo] trước khi mở, gặp 403 thì đổi link và mở lại đúng đoạn. */
@UnstableApi
class NguonDoiLink(private val goc: DataSource.Factory, private val bo: BoDoiLink) : DataSource.Factory {
    override fun createDataSource(): DataSource = object : DataSource {
        private var trong: DataSource = goc.createDataSource()
        private val nghe = ArrayList<TransferListener>()

        override fun addTransferListener(l: TransferListener) { nghe.add(l); trong.addTransferListener(l) }

        override fun open(s: DataSpec): Long {
            val u = s.uri.toString()
            val s1 = bo.thay(u).let { if (it == u) s else s.buildUpon().setUri(Uri.parse(it)).build() }
            try {
                return trong.open(s1)
            } catch (e: HttpDataSource.InvalidResponseCodeException) {
                if (e.responseCode != 403) throw e
                val moi = bo.layMoi(s1.uri.toString()) ?: throw e
                try { trong.close() } catch (_: Throwable) {}
                trong = goc.createDataSource().also { d -> nghe.forEach { d.addTransferListener(it) } }
                return trong.open(s1.buildUpon().setUri(Uri.parse(moi)).build())
            }
        }

        override fun read(buffer: ByteArray, offset: Int, length: Int): Int = trong.read(buffer, offset, length)
        override fun getUri(): Uri? = trong.uri
        override fun getResponseHeaders(): Map<String, List<String>> = trong.responseHeaders
        override fun close() = trong.close()
    }
}
