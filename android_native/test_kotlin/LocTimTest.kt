package com.dichsongngu.dich_song_ngu

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

/** 1.7.3.8: mã sp phải khớp đúng mã youtube.com tạo ra. */
class LocTimTest {
    @Test fun khongChonGi() = assertNull(LocTim.ma(mapOf("uu" to 0)))
    @Test fun video4k() = assertEquals("EgJwAQ%3D%3D", LocTim.ma(mapOf("dac" to listOf("4k"))))         // youtube: chỉ 4K
    @Test fun ngan() = assertEquals("EgIYAQ%3D%3D", LocTim.ma(mapOf("dai" to 1)))                      // youtube: dưới 4 phút
    @Test fun ngayTaiLen() = assertEquals("CAI%3D", LocTim.ma(mapOf("uu" to 1)))                        // youtube: sắp theo ngày tải lên
    @Test fun chiVideo() = assertEquals("EgIQAQ%3D%3D", LocTim.ma(mapOf("loai" to 1)))
    @Test fun homNayVideoPhuDe() = assertEquals("EgYIAhABKAE%3D", LocTim.ma(mapOf("ngay" to 1, "loai" to 1, "dac" to listOf("phude"))))
}
