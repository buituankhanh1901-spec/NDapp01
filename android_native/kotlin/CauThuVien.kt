package com.dichsongngu.dich_song_ngu

// 1.9.0 Cầu nối giao diện ↔ thư viện, Riêng tư, ổ mạng, TV, dịch file. Tách khỏi MainActivity cho dễ sửa (sai đâu sửa đấy).
// LỖI DỰ KIẾN:
//  CT1 người dùng bấm nhanh hai lần (xin quyền, chọn file, vân tay) → lần trước được trả "huy", không treo
//  CT2 vân tay: máy < Android 9 hoặc chưa cài vân tay → "khongCo" (giao diện ẩn nút vân tay)
//  CT3 Drive: giữ quyền đọc file lâu dài (takePersistableUriPermission) → mở lại từ Lịch sử vẫn được

import android.app.Activity
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.provider.MediaStore
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

class CauThuVien(private val a: Activity) {
    private var choQuyen: MethodChannel.Result? = null
    private var choTep: MethodChannel.Result? = null
    private var choXoa: ((Boolean) -> Unit)? = null

    init { ThuVien.gan(a); OMang.gan(a) }

    private fun nen(r: MethodChannel.Result, viec: () -> Any?) {
        Thread { val kq = try { viec() } catch (e: Throwable) { NhatKy.loi("Thư viện", e); mapOf("loi" to (e.message ?: "loi")) }; a.runOnUiThread { r.success(kq) } }.start()
    }

    /** true = đã xử lý. */
    fun xu(c: MethodCall, r: MethodChannel.Result): Boolean {
        when (c.method) {
            // ---- thư viện trong máy ----
            "tvCoQuyen" -> r.success(ThuVien.coQuyen(a))
            "tvXinQuyen" -> { if (ThuVien.coQuyen(a)) r.success(true) else { choQuyen?.success(false); choQuyen = r; a.requestPermissions(arrayOf(ThuVien.quyen()), MA_QUYEN) } }
            "tvThuMuc" -> nen(r) { ThuVien.thuMuc(a) }
            "tvVideo" -> nen(r) { ThuVien.video(a, c.argument<String>("thuMuc")) }
            "tepDangKy" -> r.success(KhoTep.dangKy(a, c.argument("uri") ?: "", c.argument("ten") ?: "", c.argument("nhan") ?: ""))
            "tepChon" -> chonTep(r)                                                              // Drive và nơi khác (chọn được nhiều file)
            "tepDsNhan" -> r.success(KhoTep.dsNhan(a, c.argument("nhan") ?: ""))
            // ---- dịch file ----
            "tepDich" -> {
                val id = c.argument<String>("id") ?: ""
                val t = KhoTep.lay(a, id)
                if (t == null) r.success("khongThayFile")
                else nen(r) { NgheTep.batDau(a, id, KhoTep.linkPhat(a, t), (c.argument<Number>("ms") ?: 0).toLong(), c.argument("khoa") ?: "", c.argument("dich") ?: "vi"); "ok" }
            }
            "tepDichDung" -> { NgheTep.dung(); r.success(null) }
            "tepDichUuTien" -> { NgheTep.uuTien(c.argument("id") ?: "", (c.argument<Number>("ms") ?: 0).toLong()); r.success(null) }
            "tepDichTT" -> r.success(NgheTep.tt)
            // ---- ổ mạng ----
            "omDs" -> r.success(OMang.dsMay(a).map { mapOf("ten" to it.ten, "host" to it.host, "user" to it.user) })
            "omThem" -> nen(r) { OMang.them(a, c.argument("diaChi") ?: "", c.argument("user") ?: "", c.argument("matKhau") ?: "", c.argument("ten") ?: "") }
            "omXoa" -> { OMang.xoaMay(a, c.argument("host") ?: ""); r.success(null) }
            "omQuet" -> nen(r) { OMang.quet() }
            "omMo" -> nen(r) { OMang.ds(c.argument("host") ?: "", c.argument("duong") ?: "") }
            // ---- Riêng tư ----
            "riengCoPin" -> r.success(KetRieng.coPin(a))
            "riengDatPin" -> nen(r) { KetRieng.datPin(a, c.argument("pin") ?: "") }
            "riengThuPin" -> nen(r) { KetRieng.thuPin(a, c.argument("pin") ?: "") }
            "riengCoVanTay" -> r.success(coVanTay())
            "riengVanTay" -> vanTay(r)
            "riengKhoa" -> { KetRieng.khoaLai(); r.success(null) }
            "riengChoPin" -> r.success(KetRieng.choPin(a))
            "riengBaoMat" -> {   // 1.9.7 T1: màn két không hiện trong "ứng dụng gần đây", không chụp màn hình được
                val bat = c.argument<Boolean>("bat") == true
                a.runOnUiThread { if (bat) a.window.addFlags(android.view.WindowManager.LayoutParams.FLAG_SECURE) else a.window.clearFlags(android.view.WindowManager.LayoutParams.FLAG_SECURE) }
                r.success(null)
            }
            "riengMo" -> r.success(KetRieng.mo)
            "riengDs" -> nen(r) { KetRieng.dsMap(a).map { m -> m + ("anh" to MayChu.dangKy("r/a/${m["id"]}") { KetRieng.nguonAnh(a, m["id"] as String) }) } }
            "riengThem" -> {
                val uri = Uri.parse(c.argument<String>("uri") ?: "")
                nen(r) { KetRieng.them(a, uri, c.argument("ten") ?: "video.mp4") { u -> xoaGoc(u) } }
            }
            "riengTienDo" -> r.success(KetRieng.tienDo)
            "riengXoa" -> nen(r) { KetRieng.xoa(a, c.argument("id") ?: ""); true }
            "riengDuaRa" -> nen(r) { KetRieng.duaRa(a, c.argument("id") ?: "") }
            "riengPhat" -> r.success(KhoTep.dangKy(a, "rieng:" + (c.argument<String>("id") ?: ""), c.argument("ten") ?: "", "Riêng tư"))
            // ---- giải mã, HDR ----
            "pgGiaiMa" -> { TrinhPhatGoc.doiGiaiMa(c.argument("che") ?: "tu", c.argument<Boolean>("napLai") != false); r.success(null) }
            "pgKhaNang" -> { val k = TrinhPhatGoc.khaNang(a); NguonYoutube.mayHdr = k["hdr10"] == true || k["hlg"] == true; r.success(k) }
            "pgUuTienHdr" -> { NguonYoutube.uuTienHdr = c.argument<Boolean>("co") != false; r.success(null) }
            // ---- TV ----
            "tvTim" -> { TruyenTv.tim(a); r.success(TruyenTv.coMangNha(a)) }
            "tvDungTim" -> { TruyenTv.dungTim(); r.success(null) }
            "tvDs" -> r.success(TruyenTv.dsMap())
            "tvPhat" -> nen(r) {
                val ma = c.argument<String>("ma") ?: ""
                val loai = TruyenTv.ds[ma]?.loai ?: return@nen "khongThay"
                val id = c.argument<String>("id") ?: ""
                val ms = (c.argument<Number>("ms") ?: 0).toLong()
                val l = TruyenTv.chuanBi(a, loai, id, c.argument("goc") ?: "en", c.argument("dich") ?: "vi", c.argument<Boolean>("phuDe") != false, ms) ?: return@nen "khongPhatDuoc"
                TruyenTv.phat(ma, c.argument("ten") ?: "", l, ms)
            }
            "tvLenh" -> { TruyenTv.lenh(c.argument("lenh") ?: "", (c.argument<Number>("ms") ?: 0).toLong()); r.success(null) }
            "tvNgat" -> { TruyenTv.ngat(); r.success(null) }
            "tvTrangThai" -> r.success(TruyenTv.trangThai())
            else -> return false
        }
        return true
    }

    // ---------- chọn file (CT3) ----------
    private fun chonTep(r: MethodChannel.Result) {
        val i = Intent(Intent.ACTION_OPEN_DOCUMENT).addCategory(Intent.CATEGORY_OPENABLE).setType("video/*")
            .putExtra(Intent.EXTRA_ALLOW_MULTIPLE, true)
            .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_GRANT_PERSISTABLE_URI_PERMISSION)
        try { choTep?.success(mapOf("huy" to true)); choTep = r; @Suppress("DEPRECATION") a.startActivityForResult(i, MA_TEP) }
        catch (e: Throwable) { NhatKy.loi("Chọn video", e); choTep = null; r.success(mapOf("loi" to "khongMo")) }
    }

    // ---------- xoá bản gốc (KR5) ----------
    private fun xoaGoc(u: Uri): Boolean {
        if (Build.VERSION.SDK_INT < 30) return try { a.contentResolver.delete(u, null, null) > 0 } catch (_: Throwable) { false }
        if (u.authority != MediaStore.AUTHORITY) return false
        val cho = java.util.concurrent.CountDownLatch(1); var ok = false
        a.runOnUiThread {
            try {
                choXoa = { b -> ok = b; cho.countDown() }
                val pi = MediaStore.createDeleteRequest(a.contentResolver, listOf(u))
                @Suppress("DEPRECATION") a.startIntentSenderForResult(pi.intentSender, MA_XOA, null, 0, 0, 0)
            } catch (e: Throwable) { NhatKy.loi("Xoá bản gốc", e); cho.countDown() }
        }
        cho.await(120, java.util.concurrent.TimeUnit.SECONDS)
        return ok
    }

    // ---------- vân tay (CT2) ----------
    private fun coVanTay(): Boolean {
        if (Build.VERSION.SDK_INT < 28) return false
        if (Build.VERSION.SDK_INT >= 29) {
            val m = a.getSystemService(android.hardware.biometrics.BiometricManager::class.java) ?: return false
            @Suppress("DEPRECATION") return m.canAuthenticate() == android.hardware.biometrics.BiometricManager.BIOMETRIC_SUCCESS
        }
        return a.packageManager.hasSystemFeature(PackageManager.FEATURE_FINGERPRINT)
    }

    private fun vanTay(r: MethodChannel.Result) {
        if (Build.VERSION.SDK_INT < 28 || !coVanTay()) { r.success("khongCo"); return }
        var daTra = false
        fun tra(s: String) { if (!daTra) { daTra = true; r.success(s) } }
        val p = android.hardware.biometrics.BiometricPrompt.Builder(a).setTitle("Riêng tư")
            .setNegativeButton("Dùng mã PIN", a.mainExecutor) { _, _ -> tra("huy") }.build()
        p.authenticate(android.os.CancellationSignal(), a.mainExecutor, object : android.hardware.biometrics.BiometricPrompt.AuthenticationCallback() {
            override fun onAuthenticationSucceeded(k: android.hardware.biometrics.BiometricPrompt.AuthenticationResult) { KetRieng.moBangVanTay(a); tra("ok") }
            override fun onAuthenticationError(ma: Int, chu: CharSequence) { tra("huy") }
        })
    }

    // ---------- kết quả từ hệ thống ----------
    fun ketQuaQuyen(ma: Int): Boolean {
        if (ma != MA_QUYEN) return false
        val ok = ThuVien.coQuyen(a); NhatKy.tt("Quyền đọc video: $ok")
        choQuyen?.success(ok); choQuyen = null; return true
    }

    fun ketQua(ma: Int, kq: Int, d: Intent?): Boolean {
        when (ma) {
            MA_XOA -> { choXoa?.invoke(kq == Activity.RESULT_OK); choXoa = null }
            MA_TEP -> {
                val r = choTep; choTep = null
                val ds = ArrayList<Uri>()
                d?.clipData?.let { cd -> for (i in 0 until cd.itemCount) cd.getItemAt(i).uri?.let { ds += it } }
                if (ds.isEmpty()) d?.data?.let { ds += it }
                if (kq != Activity.RESULT_OK || ds.isEmpty()) { r?.success(mapOf("huy" to true)); return true }
                val ra = ds.map { u ->
                    try { a.contentResolver.takePersistableUriPermission(u, Intent.FLAG_GRANT_READ_URI_PERMISSION) } catch (_: Throwable) {}
                    var ten = "video"
                    try { a.contentResolver.query(u, arrayOf(android.provider.OpenableColumns.DISPLAY_NAME), null, null, null)?.use { if (it.moveToFirst()) ten = it.getString(0) ?: ten } } catch (_: Throwable) {}
                    val nhan = if (u.authority?.contains("google.android.apps.docs") == true) "Google Drive" else "File đã chọn"
                    mapOf("id" to KhoTep.dangKy(a, u.toString(), ten, nhan), "ten" to ten, "nhan" to nhan, "uri" to u.toString())
                }
                NhatKy.tt("Chọn ${ra.size} file")
                r?.success(ra.first() + ("ds" to ra))
            }
            else -> return false
        }
        return true
    }

    companion object { const val MA_QUYEN = 4481; const val MA_TEP = 4482; const val MA_XOA = 4483 }
}
