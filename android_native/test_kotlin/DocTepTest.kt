package com.dichsongngu.dich_song_ngu

import org.junit.Assert.assertEquals
import org.junit.Test
import java.io.ByteArrayInputStream
import java.io.ByteArrayOutputStream
import java.util.zip.ZipEntry
import java.util.zip.ZipOutputStream

class DocTepTest {
    @Test fun dt1_gioiHan() {
        val s = DocTep.chu(ByteArrayInputStream(ByteArray(100) { 'a'.code.toByte() }), tran = 10)
        assertEquals(10, s.length)
    }
    @Test fun dt2_zipTakeout() {
        val o = ByteArrayOutputStream()
        ZipOutputStream(o).use { z ->
            z.putNextEntry(ZipEntry("Takeout/YouTube/README.txt")); z.write("x".toByteArray()); z.closeEntry()
            z.putNextEntry(ZipEntry("Takeout/YouTube/subscriptions/subscriptions.csv")); z.write("Channel Id,Channel Url,Channel Title\nUC1".toByteArray()); z.closeEntry()
        }
        assertEquals("Channel Id,Channel Url,Channel Title\nUC1", DocTep.chu(ByteArrayInputStream(o.toByteArray())))
    }
    @Test fun dt2_zipKhongCo() {
        val o = ByteArrayOutputStream()
        ZipOutputStream(o).use { z -> z.putNextEntry(ZipEntry("a.txt")); z.write("x".toByteArray()); z.closeEntry() }
        assertEquals("", DocTep.chu(ByteArrayInputStream(o.toByteArray())))
    }
    @Test fun chuThuong() = assertEquals("Kênh A", DocTep.chu(ByteArrayInputStream("Kênh A".toByteArray())))
}
