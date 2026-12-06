package com.dichsongngu.dich_song_ngu

import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyProperties
import android.util.Base64
import java.security.KeyStore
import javax.crypto.Cipher
import javax.crypto.KeyGenerator
import javax.crypto.SecretKey
import javax.crypto.spec.GCMParameterSpec

// 1.6.14 E: mã hoá khoá AI của người dùng bằng khoá AES-256 nằm trong Android Keystore (không rút ra được khỏi máy).
//  KK1 mã hoá: iv 12 byte + bản mã GCM, gói base64 → Dart lưu "mk1:<base64>" trong SharedPreferences
//  KK2 giải mã lỗi (khoá hệ thống bị xoá, dữ liệu hỏng) → trả null, Dart coi như chưa có khoá, người dùng nhập lại; không văng
//  KK3 không bao giờ ghi khoá (bản rõ hay bản mã) vào hộp đen
object KhoKhoa {
    private const val TEN = "khoa_ai_nghe_dich"
    private const val IV = 12

    private fun khoa(): SecretKey {
        val ks = KeyStore.getInstance("AndroidKeyStore").apply { load(null) }
        (ks.getEntry(TEN, null) as? KeyStore.SecretKeyEntry)?.let { return it.secretKey }
        val g = KeyGenerator.getInstance(KeyProperties.KEY_ALGORITHM_AES, "AndroidKeyStore")
        g.init(KeyGenParameterSpec.Builder(TEN, KeyProperties.PURPOSE_ENCRYPT or KeyProperties.PURPOSE_DECRYPT)
            .setBlockModes(KeyProperties.BLOCK_MODE_GCM).setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE)
            .setKeySize(256).build())
        return g.generateKey()
    }

    fun maHoa(s: String): String? = try {
        val c = Cipher.getInstance("AES/GCM/NoPadding").apply { init(Cipher.ENCRYPT_MODE, khoa()) }
        Base64.encodeToString(c.iv + c.doFinal(s.toByteArray(Charsets.UTF_8)), Base64.NO_WRAP)
    } catch (e: Throwable) { NhatKy.loi("Mã hoá khoá lỗi: ${e.javaClass.simpleName}"); null }

    fun giaiMa(b64: String): String? = try {
        val b = Base64.decode(b64, Base64.NO_WRAP)
        if (b.size <= IV) null else {
            val c = Cipher.getInstance("AES/GCM/NoPadding").apply { init(Cipher.DECRYPT_MODE, khoa(), GCMParameterSpec(128, b, 0, IV)) }
            String(c.doFinal(b, IV, b.size - IV), Charsets.UTF_8)
        }
    } catch (e: Throwable) { NhatKy.loi("Giải mã khoá lỗi: ${e.javaClass.simpleName}"); null }
}
