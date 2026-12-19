@file:OptIn(androidx.media3.common.util.UnstableApi::class)

package com.dichsongngu.dich_song_ngu

// TRÌNH PHÁT KHÔNG QUẢNG CÁO (1.6.5): ExoPlayer (media3) phát thẳng luồng YouTube lấy bằng NewPipe Extractor,
// giống app NewPipe. Hình vẽ lên một "texture" của Flutter (không dùng khung nhúng nên không giật, xoay ngang được).
//
// LỖI DỰ KIẾN:
//  P1 lấy luồng lỗi / phát lỗi (403, hết hạn link, mạng) → báo "loi" cho giao diện → giao diện chuyển sang trình phát chính thức, ghi hộp đen
//  P2 mở video khác khi video cũ đang phát → dừng video cũ, không phát chồng 2 tiếng
//  P3 bấm mở 2 video liên tiếp rất nhanh → chỉ video bấm sau cùng được phát (lượt lấy luồng cũ về muộn thì bỏ)
//  P4 app ra nền mà KHÔNG bật Phát nền và không thu nhỏ → tạm dừng (đúng như YouTube thường)
//  P5 Phát nền: tắt luồng hình (đỡ pin, đỡ mạng), hiện thẻ điều khiển trên màn khoá (lùi 10 giây, dừng, tới 10 giây)
//  P6 tai nghe rút ra / cuộc gọi đến → tạm dừng (handleAudioBecomingNoisy + audio focus)
//  P7 bề mặt vẽ bị huỷ khi app ra nền rồi tạo lại → gắn lại bề mặt mới, không màn đen
// 1.7.3:
//  A1 (thay P4) app ra nền / tắt màn hình khi đang phát → phát tiếp CHỈ TIẾNG (tắt luồng hình cho đỡ pin), quay lại → bật hình
//  A2 dịch vụ phát nền bật lúc mở video (app đang ở trước); KHÔNG bật lúc đã ra nền (Android 12+ cấm → văng)
//  A3 đang tạm dừng mà ra nền → giữ tạm dừng
//  A4 báo đang chạy / dừng để giao diện giữ màn hình sáng (doiChay)
// 1.7.7 LIVE:
//  LV1 video trực tiếp → phát HLS, đứng sau trực tiếp HlsLive.DO_TRE_MS (để kịp nghe + dịch trước, phụ đề khớp từng câu)
//  LV2 trangThai trả "gio" = giờ thật đang chiếu (khớp với giờ của câu dịch), "tre" = đang chậm bao nhiêu
//  LV3 rơi khỏi cửa sổ live (mạng chậm lâu) → nhảy về vị trí mặc định, phát tiếp, không báo lỗi
//  LV4 "Trực tiếp" → nhảy sát trực tiếp; "Khớp phụ đề" → lùi lại cho đủ độ trễ
// 1.8.0 ĐỢT 1:
//  D1 âm lượng video tới 200%: phần quá 100% dùng LoudnessEnhancer (tăng dB), dưới 100% hạ player.volume như cũ
//  D2 bỏ qua đoạn im lặng (skipSilence của ExoPlayer), nhớ qua các video
//  D3 chỉnh lệch tiếng: bộ xử lý LechTieng nằm trong đường tiếng (xem LechTieng.kt)
//  D4 nghe rõ lời thoại = cân bằng tiếng nói cũ + lọc bớt tiếng trầm, nâng dải giọng nói 1–4 kHz
//  D5 chụp khung hình từ bề mặt vẽ (ChupKhung.kt)
// 1.9.0:
//  G1 chọn cách giải mã: Tự động / Phần cứng (ưu tiên chip giải mã) / Phần mềm (chỉ bộ giải mã phần mềm của Android); đổi → nạp lại đúng chỗ
//  G2 khả năng của máy: màn hình HDR10 / HLG / HDR10+ / Dolby Vision, tiếng Dolby (E-AC3, Atmos), DTS
//  G3 phát file (trong máy, Drive, ổ mạng, Riêng tư) bằng mã tep_ → cùng màn phát, cùng nút
//  G4 (1.9.1) tiếng Dolby (AC3, E-AC3, TrueHD) và DTS: máy không có bộ giải → FFmpeg giải bằng phần mềm (ra 2 loa / tai nghe)
//  G5 (1.9.1) Dolby Vision hồ sơ 8 (có lớp HDR10 / HLG bên dưới): máy không có bộ giải DV → phát lớp HDR10 / HLG (media3 tự làm);
//     hồ sơ 5 chỉ có trên máy có bộ giải DV thật (chưa có bộ giải mở nào làm được trên điện thoại)
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Handler
import android.os.Looper
import androidx.media3.common.AudioAttributes
import androidx.media3.common.C
import androidx.media3.common.MediaItem
import androidx.media3.common.MediaMetadata
import androidx.media3.common.PlaybackException
import androidx.media3.common.Player
import androidx.media3.common.VideoSize
import androidx.media3.exoplayer.ExoPlayer
import androidx.media3.exoplayer.dash.DashMediaSource
import androidx.media3.exoplayer.dash.DefaultDashChunkSource
import androidx.media3.exoplayer.dash.manifest.DashManifestParser
import androidx.media3.exoplayer.hls.HlsMediaSource
import androidx.media3.datasource.DefaultHttpDataSource
import androidx.media3.exoplayer.source.MediaSource
import androidx.media3.exoplayer.source.MergingMediaSource
import androidx.media3.exoplayer.source.ProgressiveMediaSource
import androidx.media3.session.CommandButton
import androidx.media3.session.MediaSession
import io.flutter.view.TextureRegistry

object TrinhPhatGoc {
    var player: ExoPlayer? = null; private set
    var phien: MediaSession? = null; private set
    private var be: TextureRegistry.SurfaceProducer? = null
    private val chinh = Handler(Looper.getMainLooper())

    @Volatile private var luotMo = 0                    // P3
    var id = ""; private set
    var loi = ""; private set
    var nen = false; private set
    private var tuNen = false          // A1: app tự tắt hình vì ra nền (khác với người dùng bật Phát nền)
    private var dvChay = false         // A2
    /** A4: MainActivity đặt để giữ màn hình sáng khi đang phát. */
    var doiChay: ((Boolean) -> Unit)? = null
    var doNet: List<Int> = emptyList(); private set
    var caoDangPhat = 0; private set
    var live = false; private set
    private var rong = 0; private var cao = 0

    private val ytDash = YoutubeHttpDataSource.Factory().setRangeParameterEnabled(true).setRnParameterEnabled(true)
    private val ytThang = YoutubeHttpDataSource.Factory().setRangeParameterEnabled(false).setRnParameterEnabled(true)

    private fun tao(ctx: Context): ExoPlayer {
        player?.let { return it }
        val p = ExoPlayer.Builder(ctx.applicationContext)
            .setAudioAttributes(AudioAttributes.Builder().setUsage(C.USAGE_MEDIA).setContentType(C.AUDIO_CONTENT_TYPE_MOVIE).build(), true)   // P6
            .setHandleAudioBecomingNoisy(true)
            .setSeekBackIncrementMs(10_000).setSeekForwardIncrementMs(10_000)
            .setWakeMode(C.WAKE_MODE_NETWORK)
            .setRenderersFactory(object : androidx.media3.exoplayer.DefaultRenderersFactory(ctx.applicationContext) {   // D3
                override fun buildAudioSink(c: Context, f: Boolean, pp: Boolean): androidx.media3.exoplayer.audio.AudioSink =
                    androidx.media3.exoplayer.audio.DefaultAudioSink.Builder(c).setEnableFloatOutput(f).setEnableAudioTrackPlaybackParams(pp)
                        .setAudioProcessors(arrayOf(LechTieng)).build()
                // G4 (1.9.1): máy không có bộ giải Dolby / DTS → giải bằng FFmpeg (phần mềm), đứng SAU bộ giải của máy
                override fun buildAudioRenderers(c: Context, che: Int, sel: androidx.media3.exoplayer.mediacodec.MediaCodecSelector, lui: Boolean,
                                                 sink: androidx.media3.exoplayer.audio.AudioSink, h: android.os.Handler,
                                                 nghe: androidx.media3.exoplayer.audio.AudioRendererEventListener, ra: ArrayList<androidx.media3.exoplayer.Renderer>) {
                    super.buildAudioRenderers(c, che, sel, lui, sink, h, nghe, ra)
                    try { ra.add(io.github.anilbeesetti.nextlib.media3ext.ffdecoder.FfmpegAudioRenderer(h, nghe, sink)) }
                    catch (e: Throwable) { NhatKy.loi("Nạp FFmpeg", e) }
                }
            }.apply {
                setEnableDecoderFallback(true)
                setMediaCodecSelector { mime, an, ngam ->                                            // G1
                    val ds = androidx.media3.exoplayer.mediacodec.MediaCodecUtil.getDecoderInfos(mime, an, ngam)
                    when (giaiMa) {
                        "cung" -> ds.sortedBy { if (it.hardwareAccelerated) 0 else 1 }
                        "mem" -> ds.filter { it.softwareOnly }.ifEmpty { ds }
                        else -> ds
                    }
                }
            })
            .build()
        p.skipSilenceEnabled = boIm                                                          // D2
        p.addListener(object : Player.Listener {
            override fun onPlayerError(e: PlaybackException) {
                if (e.errorCode == PlaybackException.ERROR_CODE_BEHIND_LIVE_WINDOW) {         // LV3
                    NhatKy.tt("Live: rơi khỏi cửa sổ trực tiếp → về vị trí mặc định")
                    player?.let { it.seekToDefaultPosition(); it.prepare() }
                    return
                }
                // 1.9.9 MG1 (hộp đen 19/12): mất mạng chốc lát (tắt màn hình, đổi trạm, thang máy) → trước đây báo lỗi ngay,
                //  giao diện chuyển sang trình phát chính thức — trình phát đó không phát nền được nên nhạc tắt luôn.
                //  Giờ: lỗi mạng thì chờ rồi thử lại ngay tại chỗ (giữ vị trí), tối đa ~2 phút; quá lâu mới báo lỗi.
                val loiMang = e.errorCode == PlaybackException.ERROR_CODE_IO_NETWORK_CONNECTION_FAILED || e.errorCode == PlaybackException.ERROR_CODE_IO_NETWORK_CONNECTION_TIMEOUT
                if (loiMang && thuMang < 40 && id.isNotEmpty()) {
                    thuMang++
                    if (thuMang == 1) NhatKy.tt("Mất mạng khi phát → chờ có mạng rồi phát tiếp tại chỗ (${e.errorCodeName})")
                    val luot = luotMo
                    chinh.postDelayed({ if (luot == luotMo) player?.prepare() }, 3000)
                    return
                }
                if (loiMang) NhatKy.tt("Mất mạng quá lâu (${thuMang * 3} giây) → báo lỗi")
                loi = "${e.errorCodeName}: ${e.cause?.message ?: e.message ?: ""}".take(200)
                NhatKy.loi("Trình phát không quảng cáo: $loi")                 // P1
            }
            override fun onPositionDiscontinuity(cu: Player.PositionInfo, moi: Player.PositionInfo, lyDo: Int) {
                if (lyDo == Player.DISCONTINUITY_REASON_SEEK || lyDo == Player.DISCONTINUITY_REASON_SEEK_ADJUSTMENT) LongTieng.baoTua()   // L21
            }
            override fun onIsPlayingChanged(dangChay: Boolean) {
                if (dangChay && thuMang > 0) { NhatKy.tt("Có mạng lại → phát tiếp (sau ${thuMang} lần thử)"); thuMang = 0 }   // MG1
                doiChay?.invoke(dangChay)
            }    // A4
            override fun onTracksChanged(tr: androidx.media3.common.Tracks) {
                boGiai = tr.groups.firstOrNull { it.type == C.TRACK_TYPE_VIDEO && it.isSelected }?.let { g -> (0 until g.length).firstOrNull { g.isTrackSelected(it) }?.let { g.getTrackFormat(it).codecs } } ?: ""
            }
            override fun onVideoSizeChanged(v: VideoSize) {
                if (v.width > 0 && v.height > 0) { rong = v.width; cao = v.height; be?.setSize(v.width, v.height) }
            }
        })
        val mo = ctx.packageManager.getLaunchIntentForPackage(ctx.packageName)?.addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP)
        val nut = listOf(
            CommandButton.Builder(CommandButton.ICON_SKIP_BACK_10).setDisplayName("Lùi 10 giây").setPlayerCommand(Player.COMMAND_SEEK_BACK).setSlots(CommandButton.SLOT_BACK).build(),
            CommandButton.Builder(CommandButton.ICON_SKIP_FORWARD_10).setDisplayName("Tới 10 giây").setPlayerCommand(Player.COMMAND_SEEK_FORWARD).setSlots(CommandButton.SLOT_FORWARD).build(),
        )
        val minh = ctx.packageName
        val b = MediaSession.Builder(ctx.applicationContext, p).setId("dich_song_ngu").setMediaButtonPreferences(nut)
            .setCallback(object : MediaSession.Callback {
                // 1.6.14 Q7: chỉ nhận hệ thống (màn khoá, thông báo, tai nghe Bluetooth) và chính app; app lạ bị từ chối
                override fun onConnect(s: MediaSession, c: MediaSession.ControllerInfo): MediaSession.ConnectionResult =
                    if (choPhepDieuKhien(c.isTrusted, c.packageName, minh)) super.onConnect(s, c)
                    else { NhatKy.tt("Phát nền: từ chối ${c.packageName}"); MediaSession.ConnectionResult.reject() }
            })
        if (mo != null) b.setSessionActivity(PendingIntent.getActivity(ctx, 7, mo, PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT))
        phien = b.build()
        p.addAnalyticsListener(object : androidx.media3.exoplayer.analytics.AnalyticsListener {
            override fun onVideoDecoderInitialized(e: androidx.media3.exoplayer.analytics.AnalyticsListener.EventTime, ten: String, a: Long, b: Long) { tenGiai = ten; NhatKy.tt("Giải mã hình: $ten") }
        })
        player = p
        return p
    }

    /** Gắn bề mặt vẽ của Flutter (một lần). Trả về mã texture cho widget Texture. */
    fun beVe(ctx: Context, dk: TextureRegistry): Long {
        val p = tao(ctx)
        be?.let { return it.id() }
        val s = dk.createSurfaceProducer()
        s.setCallback(object : TextureRegistry.SurfaceProducer.Callback {                 // P7
            override fun onSurfaceAvailable() { player?.setVideoSurface(s.surface) }
            override fun onSurfaceCleanup() { player?.clearVideoSurface() }
        })
        if (rong > 0) s.setSize(rong, cao)
        p.setVideoSurface(s.surface)
        be = s
        return s.id()
    }

    /** Mở video: lấy luồng ở luồng phụ rồi phát. xong(null) = đang phát; xong(lỗi) = không phát được (P1). */
    fun mo(ctx: Context, vid: String, batDauMs: Long, xong: (Map<String, Any?>) -> Unit) {
        val p = tao(ctx)
        val luot = ++luotMo
        chinh.removeCallbacks(tatHan); if (nen || tuNen) NhatKy.tt("Đổi bài: giữ phát nền")   // NỀN2
        thuMang = 0
        p.stop(); p.clearMediaItems(); loi = ""; id = vid; rong = 0; cao = 0; live = false   // P2
        batDichVu(ctx)                                                                      // A2
        NhatKy.tt("Trình phát không quảng cáo: lấy luồng $vid")
        Thread {
            val t0 = System.currentTimeMillis()
            val kq = try { Result.success(NguonYoutube.layLuong(vid)) } catch (e: Throwable) { Result.failure(e) }
            chinh.post {
                if (luot != luotMo) { NhatKy.tt("Bỏ luồng $vid (đã mở video khác)"); return@post }   // P3
                kq.fold({ ph ->
                    try {
                        p.setMediaSource(nguon(ph)); p.prepare()
                        if (canBangBat) canBang(true)
                        apTangAm()
                        if (batDauMs > 0) p.seekTo(batDauMs)
                        p.playWhenReady = true
                        doNet = ph.doNet; caoDangPhat = ph.cao; live = ph.hls != null; phatCuoi = ph
                        NhatKy.tt("Phát $vid sau ${System.currentTimeMillis() - t0}ms: ${ph.moTa()}, ${ph.hinh?.url?.let { u -> "nguồn " + (Regex("[?&]c=([A-Za-z_]+)").find(u)?.groupValues?.get(1) ?: "?") + (if ("pot=" in u) " có" else " không") + " poToken" } ?: ""}")   // 1.9.7 A9: chẩn đoán 403 sau ~1 phút
                        xong(mapOf("ok" to true, "ten" to ph.ten, "kenh" to ph.kenh, "giay" to ph.giay, "doNet" to ph.doNet, "cao" to ph.cao, "live" to live, "hls" to (ph.hls ?: "")))
                    } catch (e: Throwable) { loi = e.javaClass.simpleName + " " + (e.message ?: ""); NhatKy.loi("Dựng nguồn phát $vid", e); xong(mapOf("ok" to false, "loi" to loi)) }
                }, { e ->
                    loi = e.javaClass.simpleName + " " + (e.message ?: "").take(150)
                    NhatKy.loi("Lấy luồng $vid", e)
                    xong(mapOf("ok" to false, "loi" to loi))
                })
            }
        }.start()
    }

    // ---------- 1.9.0 ----------
    @Volatile var giaiMa = "tu"; private set
    @Volatile private var tenGiai = ""
    @Volatile private var boGiai = ""
    @Volatile var phatCuoi: NguonYoutube.Phat? = null; private set

    /** G1: đổi cách giải mã → nạp lại bộ giải mã, phát tiếp đúng chỗ. */
    fun doiGiaiMa(che: String, napLai: Boolean = true) {
        if (che == giaiMa && napLai) return
        giaiMa = che; NhatKy.tt("Cách giải mã: $che")
        if (!napLai) return
        val p = player ?: return
        if (p.mediaItemCount == 0) return
        val vt = p.currentPosition; val chay = p.playWhenReady
        p.stop(); p.prepare(); p.seekTo(vt); p.playWhenReady = chay
    }

    /** G2 */
    fun khaNang(ctx: Context): Map<String, Any?> {
        val kq = HashMap<String, Any?>()
        try {
            val d = (ctx.getSystemService(Context.DISPLAY_SERVICE) as android.hardware.display.DisplayManager).getDisplay(android.view.Display.DEFAULT_DISPLAY)
            @Suppress("DEPRECATION") val loai = d?.hdrCapabilities?.supportedHdrTypes ?: IntArray(0)
            kq["hdr10"] = 2 in loai; kq["hlg"] = 3 in loai; kq["hdr10p"] = 4 in loai; kq["dv"] = 1 in loai
        } catch (_: Throwable) {}
        val ten = try { android.media.MediaCodecList(android.media.MediaCodecList.ALL_CODECS).codecInfos.filter { !it.isEncoder }.flatMap { it.supportedTypes.toList() }.map { it.lowercase() }.toSet() } catch (_: Throwable) { emptySet() }
        kq["dvGiai"] = "video/dolby-vision" in ten
        kq["dolby"] = "audio/eac3" in ten || "audio/ac3" in ten
        kq["atmos"] = "audio/eac3-joc" in ten || "audio/ac4" in ten
        kq["dts"] = ten.any { it.startsWith("audio/vnd.dts") }
        // G4: thứ máy không có thì FFmpeg giải được
        val ff = try { io.github.anilbeesetti.nextlib.media3ext.ffdecoder.FfmpegLibrary.isAvailable() } catch (_: Throwable) { false }
        fun ffCo(m: String) = ff && try { io.github.anilbeesetti.nextlib.media3ext.ffdecoder.FfmpegLibrary.supportsFormat(m) } catch (_: Throwable) { false }
        kq["dtsMem"] = kq["dts"] != true && ffCo("audio/vnd.dts")
        kq["dolbyMem"] = kq["dolby"] != true && (ffCo("audio/ac3") || ffCo("audio/eac3"))
        kq["truehd"] = ten.contains("audio/true-hd") || ffCo("audio/true-hd")
        kq["dvHdr"] = kq["dv"] != true && (kq["hdr10"] == true || kq["hlg"] == true)     // G5: DV hồ sơ 8 phát lớp HDR
        return kq
    }

    /** G3: mở file theo mã tep_. */
    fun moTepPhat(ctx: Context, id: String, batDauMs: Long, xong: (Map<String, Any?>) -> Unit) {
        val t = KhoTep.lay(ctx, id) ?: return xong(mapOf("ok" to false, "loi" to "khongThayFile"))
        val p = tao(ctx)
        ++luotMo
        chinh.removeCallbacks(tatHan); if (nen || tuNen) NhatKy.tt("Đổi bài: giữ phát nền")   // NỀN2
        p.stop(); p.clearMediaItems(); loi = ""; this.id = id; rong = 0; cao = 0; live = false; phatCuoi = null
        batDichVu(ctx)
        Thread {
            val link = try { KhoTep.linkPhat(ctx, t) } catch (e: Throwable) { null }
            chinh.post {
                if (link == null) { xong(mapOf("ok" to false, "loi" to "khongMoDuoc")); return@post }
                try {
                    val md = MediaMetadata.Builder().setTitle(t.ten).setArtist(t.nhan).build()
                    p.setMediaItem(MediaItem.Builder().setUri(Uri.parse(link)).setMediaId(id).setMediaMetadata(md).build())
                    p.prepare(); if (canBangBat) canBang(true); apTangAm()
                    if (batDauMs > 0) p.seekTo(batDauMs); p.playWhenReady = true
                    doNet = emptyList(); caoDangPhat = 0
                    NhatKy.tt("Phát file ${t.nhan}")
                    xong(mapOf("ok" to true, "ten" to t.ten, "kenh" to t.nhan, "giay" to 0L, "doNet" to emptyList<Int>(), "cao" to 0, "live" to false, "hls" to ""))
                } catch (e: Throwable) { NhatKy.loi("Phát file", e); xong(mapOf("ok" to false, "loi" to (e.message ?: "loi"))) }
            }
        }.start()
    }

    /** 1.7.3 D7: phát file đã tải trong máy (không cần mạng). */
    fun moTep(ctx: Context, uri: String, ten: String, batDauMs: Long) {
        val p = tao(ctx)
        ++luotMo
        p.stop(); p.clearMediaItems(); loi = ""; id = "tep:" + uri.hashCode(); rong = 0; cao = 0
        batDichVu(ctx)
        val md = MediaMetadata.Builder().setTitle(ten).build()
        p.setMediaItem(MediaItem.Builder().setUri(Uri.parse(uri)).setMediaMetadata(md).build())
        p.prepare(); if (batDauMs > 0) p.seekTo(batDauMs); p.playWhenReady = true
        doNet = emptyList(); caoDangPhat = 0
        NhatKy.tt("Phát file đã tải: $ten")
    }

    private fun nguon(ph: NguonYoutube.Phat): MediaSource {
        val md = MediaMetadata.Builder().setTitle(ph.ten).setArtist(ph.kenh).also { m -> if (ph.anh.isNotEmpty()) m.setArtworkUri(Uri.parse(ph.anh)) }.build()
        ph.hls?.let { u ->                                                                   // LV1
            val lc = MediaItem.LiveConfiguration.Builder().setTargetOffsetMs(HlsLive.DO_TRE_MS).setMinOffsetMs(1_500).setMaxOffsetMs(HlsLive.DO_TRE_MS + 90_000).build()
            val muc = MediaItem.Builder().setUri(u).setMediaId(ph.id).setMediaMetadata(md).setLiveConfiguration(lc).build()
            return HlsMediaSource.Factory(DefaultHttpDataSource.Factory().setUserAgent(NguonYoutube.UA).setAllowCrossProtocolRedirects(true)).createMediaSource(muc)
        }
        val muc = { u: String -> MediaItem.Builder().setUri(u).setMediaId(ph.id).setMediaMetadata(md).build() }
        val bo = BoDoiLink({ NguonYoutube.dsLinkMoi(ph.id) })                              // 1.9.8: 403 → đổi link ngay khi tải
        val fDash = NguonDoiLink(ytDash, bo); val fThang = NguonDoiLink(ytThang, bo)
        fun mot(l: NguonYoutube.Luong): MediaSource =
            if (l.dash != null) {
                val bk = DashManifestParser().parse(Uri.parse(l.url), l.dash.byteInputStream())
                DashMediaSource.Factory(DefaultDashChunkSource.Factory(fDash), fDash).createMediaSource(bk, muc(l.url))
            } else ProgressiveMediaSource.Factory(fThang).createMediaSource(muc(l.url))
        val h = ph.hinh; val t = ph.tieng
        return if (h != null && t != null) MergingMediaSource(true, mot(h), mot(t)) else mot(ph.gop!!)
    }

    fun trangThai(): Map<String, Any?> {
        val p = player ?: return mapOf("ms" to 0, "chay" to false, "loi" to loi)
        return mapOf("id" to id, "ms" to p.currentPosition, "tong" to p.duration.coerceAtLeast(0), "chay" to p.isPlaying,
            "dem" to (p.playbackState == Player.STATE_BUFFERING), "het" to (p.playbackState == Player.STATE_ENDED),
            "rong" to rong, "cao" to cao, "loi" to loi, "nen" to nen, "tuNen" to tuNen, "doNet" to doNet, "caoPhat" to caoDangPhat,
            "giaiMa" to tenGiai, "maHinh" to boGiai) + trangThaiLive(p)
    }

    /** LV2: giờ thật đang chiếu + đang chậm bao nhiêu (chỉ khi live). */
    private fun trangThaiLive(p: ExoPlayer): Map<String, Any?> {
        if (!live) return mapOf("live" to false)
        val tre = p.currentLiveOffset.let { if (it == C.TIME_UNSET) -1L else it }
        var gio = -1L
        val tl = p.currentTimeline
        if (!tl.isEmpty) {
            val w = androidx.media3.common.Timeline.Window(); tl.getWindow(p.currentMediaItemIndex, w)
            if (w.windowStartTimeMs != C.TIME_UNSET) gio = w.windowStartTimeMs + p.currentPosition
        }
        return mapOf("live" to true, "tre" to tre, "gio" to gio, "hetLive" to (p.playbackState == Player.STATE_ENDED))
    }

    /** LV4 */
    fun veTrucTiep() { val p = player ?: return; val d = p.duration; if (d != C.TIME_UNSET && d > 0) p.seekTo((d - 2_000).coerceAtLeast(0)) else p.seekToDefaultPosition() }
    fun khopPhuDe() {
        val p = player ?: return
        val tre = p.currentLiveOffset.takeIf { it != C.TIME_UNSET } ?: return p.seekToDefaultPosition()
        p.seekTo((p.currentPosition - (HlsLive.DO_TRE_MS - tre)).coerceAtLeast(0))
    }

    fun tua(ms: Long) { player?.seekTo(ms.coerceAtLeast(0)) }
    fun chay(co: Boolean) { player?.playWhenReady = co }
    // 1.6.6.1: cân bằng tiếng nói — nén dải động (DynamicsProcessing, Android 9+): tiếng nhỏ to lên, tiếng nhạc to bị ghìm
    private var boNen: android.media.audiofx.DynamicsProcessing? = null
    private var canBangBat = false
    fun canBang(co: Boolean) {
        canBangBat = co
        try {
            boNen?.release(); boNen = null
            val p = player ?: return
            if (!co || android.os.Build.VERSION.SDK_INT < 28) return
            val cfg = android.media.audiofx.DynamicsProcessing.Config.Builder(
                android.media.audiofx.DynamicsProcessing.VARIANT_FAVOR_FREQUENCY_RESOLUTION, 2, true, 4, true, 1, false, 0, true).build()
            // D4: lọc tiếng trầm (nhạc nền, ù), nâng dải giọng nói
            for ((i, b) in listOf(150f to -6f, 1000f to 0f, 4000f to 5f, 20000f to 0f).withIndex())
                cfg.setPreEqBandAllChannelsTo(i, android.media.audiofx.DynamicsProcessing.EqBand(true, b.first, b.second))
            val mbc = cfg.getMbcBandByChannelIndex(0, 0)
            mbc.isEnabled = true; mbc.threshold = -32f; mbc.ratio = 3.5f; mbc.attackTime = 5f; mbc.releaseTime = 120f; mbc.postGain = 9f
            cfg.setMbcBandAllChannelsTo(0, mbc)
            val lim = cfg.getLimiterByChannelIndex(0)
            lim.isEnabled = true; lim.threshold = -2f; lim.ratio = 10f
            cfg.setLimiterAllChannelsTo(lim)
            boNen = android.media.audiofx.DynamicsProcessing(0, p.audioSessionId, cfg).also { it.enabled = true }
            NhatKy.tt("Bật cân bằng tiếng nói (phiên âm ${p.audioSessionId})")
        } catch (e: Throwable) { NhatKy.loi("Cân bằng tiếng nói", e) }
    }

    /** 1.6.6: tốc độ phát (giữ cao độ giọng). 1.7.3 A7: 0,25–3x. */
    fun tocDo(t: Float) { player?.setPlaybackSpeed(t.coerceIn(0.25f, 3f)) }

    /** A2: bật dịch vụ phát nền (một lần mỗi video), chỉ gọi khi app đang ở trước. */
    private fun batDichVu(ctx: Context) {
        if (dvChay) return
        try { ctx.startService(Intent(ctx, PhatNenService::class.java)); dvChay = true }
        catch (e: Throwable) { NhatKy.loi("Bật dịch vụ phát nền", e) }
    }

    private fun hinh(tat: Boolean) {
        val p = player ?: return
        p.trackSelectionParameters = p.trackSelectionParameters.buildUpon().setTrackTypeDisabled(C.TRACK_TYPE_VIDEO, tat).build()
    }
    private var amGoc = 1f       // âm lượng người dùng chọn cho tiếng video
    private var heSo = 1f        // 1.6.7: hệ số hạ tiếng gốc khi giọng lồng tiếng đang nói
    private var boTo: android.media.audiofx.LoudnessEnhancer? = null
    private var phanTramAm = 100
    /** D1: 0–200%. */
    fun amLuong(phanTram: Int) {
        phanTramAm = phanTram.coerceIn(0, 200)
        amGoc = minOf(phanTramAm, 100) / 100f; player?.volume = amGoc * heSo
        apTangAm()
    }
    /** Lợi thêm (millibel) cho phần quá 100%. Tách ra để test. */
    fun loiTang(phanTram: Int): Int = if (phanTram <= 100) 0 else (2000 * kotlin.math.log10(phanTram.coerceAtMost(200) / 100.0)).toInt()
    private fun apTangAm() {
        val p = player ?: return
        val mb = loiTang(phanTramAm)
        try {
            if (mb == 0) { boTo?.enabled = false; return }
            val b = boTo ?: android.media.audiofx.LoudnessEnhancer(p.audioSessionId).also { boTo = it }
            b.setTargetGain(mb); b.enabled = true
        } catch (e: Throwable) { NhatKy.loi("Tăng âm lượng quá 100%", e) }
    }
    /** D2 */
    private var boIm = false
    fun boQuaIm(co: Boolean) { boIm = co; player?.skipSilenceEnabled = co; NhatKy.tt(if (co) "Bật bỏ qua im lặng" else "Tắt bỏ qua im lặng") }
    /** D3 */
    fun lechTieng(ms: Int) { LechTieng.dat(ms); NhatKy.tt("Lệch tiếng ${ms}ms") }
    /** D5 */
    fun chup(ctx: Context, xong: (Map<String, Any?>) -> Unit) {
        if (nen || tuNen) { xong(mapOf("loi" to "chuaCoHinh")); return }
        ChupKhung.chup(ctx, be?.surface, rong, cao, id, player?.currentPosition ?: 0) { m -> chinh.post { xong(m) } }
    }
    fun heSoGoc(f: Float) { heSo = f.coerceIn(0f, 1f); player?.volume = amGoc * heSo }

    /** P5: bật/tắt phát nền không hình. */
    fun datNen(ctx: Context, co: Boolean) {
        val p = player ?: return
        nen = co
        hinh(co || tuNen)
        if (co) batDichVu(ctx)
        NhatKy.tt(if (co) "Bật phát nền (chỉ tiếng)" else "Tắt phát nền")
    }

    /** A1/A3: app ra nền (hoặc tắt màn hình). */
    fun raNen(dangThuNho: Boolean) {
        val p = player ?: return
        if (dangThuNho || !p.isPlaying || nen) return
        if (!dvChay) { p.pause(); NhatKy.tt("App ra nền, dịch vụ phát nền chưa bật → tạm dừng"); return }   // A2: không bật được lúc này
        tuNen = true; hinh(true)
        NhatKy.tt("App ra nền → phát tiếp chỉ tiếng")
    }

    /** A1: quay lại app → bật lại hình (nếu người dùng không tự bật Phát nền). */
    fun vaoLai() {
        if (!tuNen) return
        tuNen = false
        if (!nen) { hinh(false); NhatKy.tt("Quay lại app → bật lại hình") }
    }

    // 1.9.9 NỀN2 (luồng kiểm 2 tìm ra): đổi bài = đóng video cũ rồi mở video mới ngay. Trước đây đóng là tắt hẳn Phát nền
    //  và dừng dịch vụ phát nền, rồi mở bài mới bật lại dịch vụ — nhưng lúc app đang nền Android KHÔNG cho bật lại
    //  (lỗi "Bật dịch vụ phát nền") → bài kế không phát khi tắt màn hình. Giờ: đóng chỉ dừng video; tắt nền + dịch vụ
    //  hoãn 3 giây, mở bài mới trong lúc đó thì huỷ hoãn → giữ nguyên dịch vụ, Phát nền và chế độ chỉ tiếng.
    private var ctxTat: Context? = null
    @Volatile private var thuMang = 0   // MG1: số lần thử lại vì mất mạng của video đang phát
    private val tatHan = Runnable {
        val c = ctxTat ?: return@Runnable
        if (nen) datNen(c, false)
        tuNen = false; hinh(false)
        if (dvChay) { try { c.stopService(Intent(c, PhatNenService::class.java)) } catch (_: Throwable) {}; dvChay = false }
        NhatKy.tt("Đã đóng video: tắt phát nền")
    }

    fun dong(ctx: Context) {
        luotMo++
        LongTieng.dung("đóng video")
        player?.stop(); player?.clearMediaItems(); id = ""; loi = ""
        ctxTat = ctx.applicationContext
        chinh.removeCallbacks(tatHan); chinh.postDelayed(tatHan, 3000)
    }
}

/** 1.6.14 Q7: ai được điều khiển phiên phát nền. Tách riêng để test. */
fun choPhepDieuKhien(tinCay: Boolean, goi: String, minh: String): Boolean =
    tinCay || goi == minh || goi == "com.android.systemui" || goi == "com.android.bluetooth"
