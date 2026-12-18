#!/usr/bin/env python3
"""Chỉnh phần Android do `flutter create` sinh ra: quyền, tên app, thư viện, khoá ký, code Kotlin, icon.
Chạy từ thư mục gốc của repo:  python3 tools/chinh_android.py
Chạy nhiều lần vẫn an toàn (không chèn trùng)."""
import os
import re, shutil, sys

GOC = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
NATIVE = os.path.join(GOC, 'android_native')
APP = os.path.join(GOC, 'android', 'app')
GOI = 'com/dichsongngu/dich_song_ngu'
TEN_APP = 'Nghe Dịch 01'
# 1.7.8: mã app mới theo tên app (máy coi là app khác bản cũ com.dichsongngu.dich_song_ngu).
# Gói Kotlin/namespace bên trong vẫn giữ com.dichsongngu.dich_song_ngu (Android cho phép mã app khác gói code).
MA_APP = 'com.nghedich01.nghe_dich_01'

QUYEN = [
    'android.permission.INTERNET',
    'android.permission.ACCESS_NETWORK_STATE',   # 1.8.0: hỏi khi đang dùng 4G
    'android.permission.RECORD_AUDIO',
    'android.permission.SYSTEM_ALERT_WINDOW',
    'android.permission.FOREGROUND_SERVICE',
    'android.permission.FOREGROUND_SERVICE_MEDIA_PROJECTION',
    'android.permission.FOREGROUND_SERVICE_MICROPHONE',
    'android.permission.POST_NOTIFICATIONS',
    'android.permission.MODIFY_AUDIO_SETTINGS',
    'android.permission.FOREGROUND_SERVICE_MEDIA_PLAYBACK',   # 1.6.5 phát nền
    'android.permission.WAKE_LOCK',
    'android.permission.USE_BIOMETRIC',            # 1.9.0: Riêng tư mở bằng vân tay
    'android.permission.CHANGE_WIFI_MULTICAST_STATE',   # 1.9.0: tìm TV (Chromecast, DLNA) trong mạng
    'android.permission.READ_MEDIA_VIDEO',         # 1.9.0: video trong máy (Android 13+)
    'android.permission.ACCESS_WIFI_STATE',
]
THU_VIEN = '''
dependencies {
    implementation("com.alphacephei:vosk-android:0.3.75")
    implementation("net.java.dev.jna:jna:5.18.1@aar")
    implementation("com.google.mlkit:translate:17.0.3")
    // 1.6.5: YouTube trong app không quảng cáo (NewPipe Extractor + media3 như app NewPipe)
    implementation("com.github.TeamNewPipe:NewPipeExtractor:v0.27.1")
    implementation("androidx.media3:media3-exoplayer:1.11.1")
    implementation("androidx.media3:media3-exoplayer-dash:1.11.1")
    implementation("androidx.media3:media3-exoplayer-hls:1.11.1")   // 1.7.7: xem live
    implementation("androidx.media3:media3-session:1.11.1")
    implementation("androidx.webkit:webkit:1.18.0")   // 1.7.6: đăng nhập Google (bỏ dấu WebView)
    implementation("eu.agno3.jcifs:jcifs-ng:2.1.10")   // 1.9.0: máy tính, ổ mạng (SMB 2/3, LGPL-2.1)
    implementation("org.bouncycastle:bcprov-jdk18on:1.85")   // 1.9.7: nâng thư viện mã hoá của jcifs (1.76 có lỗ hổng ASN.1 CVE-2026-13506)
    implementation("io.github.anilbeesetti:nextlib-media3ext:1.11.1-0.19.0")   // 1.9.1: giải Dolby (AC3/E-AC3/TrueHD), DTS bằng FFmpeg (GPL-3.0)
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs_nio:2.1.5")
    testImplementation("junit:junit:4.13.2")
    testImplementation("org.json:json:20240303")
}
'''


def doc(p):
    with open(p, encoding='utf-8') as f:
        return f.read()


def ghi(p, s):
    with open(p, 'w', encoding='utf-8') as f:
        f.write(s)


def can(dieu_kien, loi):
    if not dieu_kien:
        sys.exit('LỖI chinh_android: ' + loi)


def khoa_ky():
    """Đọc mật khẩu khoá ký từ android_native/khoa.properties (dòng matKhau=..., bietDanh=...). Thiếu → None."""
    jks, pr = os.path.join(NATIVE, 'dich.jks'), os.path.join(NATIVE, 'khoa.properties')
    if not (os.path.exists(jks) and os.path.exists(pr)):
        return None
    kq = {}
    for d in doc(pr).splitlines():
        if '=' in d and not d.strip().startswith('#'):
            k, v = d.split('=', 1)
            kq[k.strip()] = v.rstrip('\r\n')   # giữ nguyên mật khẩu (kể cả dấu cách ở đầu/cuối), chỉ bỏ xuống dòng (Grok soát)
    return kq if kq.get('matKhau') else None


def manifest():
    p = os.path.join(APP, 'src/main/AndroidManifest.xml')
    s = doc(p)
    # 1.6.12.2: tắt sao lưu Google và chuyển dữ liệu sang máy mới → khoá AI chỉ nằm trên máy này
    for k, v in (('android:allowBackup', 'false'), ('android:fullBackupContent', 'false'),
                 ('android:dataExtractionRules', '@xml/quy_tac_sao_luu'),
                 ('android:networkSecurityConfig', '@xml/mang_an_toan')):   # 1.6.14 Q8
        if k + '=' in s:
            s = re.sub(k + r'="[^"]*"', f'{k}="{v}"', s, count=1)   # có sẵn giá trị khác (vd "true") → ghi đè
        else:
            s = s.replace('<application', f'<application\n        {k}="{v}"', 1)
    # 1.6.12.1: thay nhãn cũ bất kể là gì (đổi tên app không cần flutter create lại)
    s, so = re.subn(r'(<application[^>]*?android:label=")[^"]*(")', lambda m: m.group(1) + TEN_APP + m.group(2), s, count=1)
    if so == 0:
        print('CẢNH BÁO: không tìm thấy android:label trong <application> — tên app chưa được đặt')
    for q in QUYEN:
        if q not in s:
            s = s.replace('<application', f'<uses-permission android:name="{q}"/>\n    <application', 1)
    if 'READ_EXTERNAL_STORAGE' not in s:   # 1.9.0: video trong máy (Android 12 trở xuống)
        s = s.replace('<application', '<uses-permission android:name="android.permission.READ_EXTERNAL_STORAGE" android:maxSdkVersion="32"/>\n    <application', 1)
    # 1.6.5: dịch vụ phát nền + cho phép cửa sổ nhỏ (Picture-in-Picture)
    if '.PhatNenService' not in s:
        can('<meta-data\n            android:name="flutterEmbedding"' in s, 'không tìm thấy chỗ chèn PhatNenService')
        s = s.replace('<meta-data\n            android:name="flutterEmbedding"',
                      '<service android:name=".PhatNenService" android:exported="true" android:foregroundServiceType="mediaPlayback">\n'
                      '            <intent-filter><action android:name="androidx.media3.session.MediaSessionService"/></intent-filter>\n'
                      '        </service>\n        <meta-data\n            android:name="flutterEmbedding"', 1)
    if 'supportsPictureInPicture' not in s:
        can('android:name=".MainActivity"' in s, 'không thấy MainActivity trong manifest')
        s = s.replace('android:name=".MainActivity"', 'android:name=".MainActivity"\n            android:supportsPictureInPicture="true"\n            android:resizeableActivity="true"', 1)
    if '.DichService' not in s:
        dv = ('<service android:name=".DichService" android:exported="false" '
              'android:foregroundServiceType="mediaProjection|microphone"/>\n        <meta-data\n            android:name="flutterEmbedding"')
        can('<meta-data\n            android:name="flutterEmbedding"' in s, 'không tìm thấy chỗ chèn service trong manifest')
        s = s.replace('<meta-data\n            android:name="flutterEmbedding"', dv, 1)
    # 1.6.0: nhận link chia sẻ từ app YouTube (nút Chia sẻ → Nghe Dịch 01)
    if 'android.intent.action.SEND' not in s:
        nhan = ('<intent-filter>\n                <action android:name="android.intent.action.SEND"/>\n'
                '                <category android:name="android.intent.category.DEFAULT"/>\n'
                '                <data android:mimeType="text/plain"/>\n            </intent-filter>\n'
                '            <intent-filter>')
        can(s.count('<intent-filter>') >= 1, 'không thấy intent-filter của MainActivity')
        s = s.replace('<intent-filter>', nhan, 1)
    ghi(p, s)


def gradle():
    p = os.path.join(APP, 'build.gradle.kts')
    can(os.path.exists(p), 'không thấy android/app/build.gradle.kts')
    s = doc(p)
    s = re.sub(r'minSdk = flutter\.minSdkVersion', 'minSdk = 26', s)   # Android 8.0+: giọng mạng, tự giảm tiếng
    s, so = re.subn(r'applicationId = "[^"]*"', f'applicationId = "{MA_APP}"', s, count=1)   # 1.7.8
    can(so == 1, 'không thấy applicationId trong android/app/build.gradle.kts')
    # 1.6.11: khoá ký KHÔNG nằm trong mã nguồn công khai. Lấy từ android_native/dich.jks + android_native/khoa.properties
    # (hai tệp này bị .gitignore chặn; trên GitHub Actions do bước "Lấy khoá ký" ghi ra từ Secrets).
    # Không có khoá → ký bằng khoá debug (bản tự build của người khác, không cập nhật đè được bản chính thức).
    mk = khoa_ky()
    if mk and 'signingConfigs {' not in s:
        # 1.6.14 Q5: mật khẩu KHÔNG chép vào build.gradle.kts; Gradle đọc khoa.properties lúc build (dấu " hay $ không làm hỏng file)
        ky = '''    signingConfigs {
        create("dich") {
            val kk = Properties().apply { rootProject.file("../android_native/khoa.properties").inputStream().use { load(it) } }
            storeFile = file("dich.jks")
            storePassword = kk.getProperty("matKhau")
            keyAlias = kk.getProperty("bietDanh") ?: "dich"
            keyPassword = kk.getProperty("matKhau")
        }
    }

    buildTypes {'''
        can('    buildTypes {' in s, 'không thấy buildTypes')
        s = s.replace('    buildTypes {', ky, 1)
        if 'import java.util.Properties' not in s:   # trong khối android {} chữ "java" bị hiểu là phần mở rộng Gradle → phải import
            s = 'import java.util.Properties\n\n' + s
    if not mk:
        print('chinh_android: CHƯA CÓ KHOÁ KÝ → dùng khoá debug (không phải bản chính thức)')
    # 1.6.14 F: bật rút gọn mã (R8). Trước đây R8 làm hỏng ML Kit (NullPointerException khi tải bộ dịch)
    #  → nay giữ nguyên toàn bộ ML Kit / Google Play services / Firebase components / NewPipe / Rhino (xem proguard-rules.pro).
    s = s.replace('signingConfig = signingConfigs.getByName("debug")',
                  'signingConfig = signingConfigs.getByName("' + ('dich' if mk else 'debug') + '")\n'
                  '            isMinifyEnabled = true\n'
                  '            isShrinkResources = true\n'
                  '            proguardFiles(getDefaultProguardFile("proguard-android-optimize.txt"), "proguard-rules.pro")')
    # 1.7.3.11: giữ x86_64 (Chromebook, máy tính bảng chip Intel, giả lập) — chỉ bỏ x86 32-bit đã lỗi thời
    s = s.replace('excludes += listOf("lib/x86/**", "lib/x86_64/**")', 'excludes += listOf("lib/x86/**")')
    if 'lib/x86/**' not in s:
        s = s.replace('    buildTypes {', '    packaging {\n        jniLibs { excludes += listOf("lib/x86/**") }\n    }\n\n    buildTypes {', 1)
    # 1.6.5: NewPipe Extractor cần thư viện Java mới hơn trên Android cũ (desugaring)
    if 'isCoreLibraryDesugaringEnabled' not in s:
        can('targetCompatibility = JavaVersion.VERSION_17' in s, 'không thấy compileOptions')
        s = s.replace('targetCompatibility = JavaVersion.VERSION_17', 'targetCompatibility = JavaVersion.VERSION_17\n        isCoreLibraryDesugaringEnabled = true', 1)
    if 'NewPipeExtractor' in s and 'media3-exoplayer-hls' not in s:   # 1.7.7: bản build cũ → chèn HLS
        s = s.replace('    implementation("androidx.media3:media3-exoplayer-dash:1.11.1")\n', '    implementation("androidx.media3:media3-exoplayer-dash:1.11.1")\n    implementation("androidx.media3:media3-exoplayer-hls:1.11.1")\n', 1)
    if 'NewPipeExtractor' in s and 'androidx.webkit' not in s:   # 1.7.6: bản build đã có danh sách cũ → chèn thêm webkit
        s = s.replace('    implementation("androidx.media3:media3-session:1.11.1")\n', '    implementation("androidx.media3:media3-session:1.11.1")\n    implementation("androidx.webkit:webkit:1.18.0")\n', 1)
    if 'jcifs-ng' in s and 'nextlib-media3ext' not in s:   # 1.9.1: FFmpeg
        s = s.replace('    implementation("eu.agno3.jcifs:jcifs-ng:2.1.10")\n', '    implementation("eu.agno3.jcifs:jcifs-ng:2.1.10")\n    implementation("io.github.anilbeesetti:nextlib-media3ext:1.11.1-0.19.0")\n', 1)
    if 'jcifs-ng' in s and 'bcprov-jdk18on' not in s:   # 1.9.7: nâng bcprov
        s = s.replace('    implementation("eu.agno3.jcifs:jcifs-ng:2.1.10")\n', '    implementation("eu.agno3.jcifs:jcifs-ng:2.1.10")\n    implementation("org.bouncycastle:bcprov-jdk18on:1.85")\n', 1)
    if 'NewPipeExtractor' in s and 'jcifs-ng' not in s:   # 1.9.0: ổ mạng
        s = s.replace('    implementation("androidx.webkit:webkit:1.18.0")\n', '    implementation("androidx.webkit:webkit:1.18.0")\n    implementation("eu.agno3.jcifs:jcifs-ng:2.1.10")\n', 1)
    if 'NewPipeExtractor' not in s:                      # bản build cũ có danh sách thư viện cũ → thay bằng danh sách mới
        s = re.sub(r'\ndependencies \{[^}]*vosk-android[^}]*\}\n', '\n', s)
        s += THU_VIEN
    ghi(p, s)
    if mk:
        shutil.copy(os.path.join(NATIVE, 'dich.jks'), os.path.join(APP, 'dich.jks'))
    ghi(os.path.join(APP, 'proguard-rules.pro'), open(os.path.join(NATIVE, 'proguard-rules.pro'), encoding='utf-8').read())
    # 1.6.5: kho jitpack cho NewPipe Extractor
    gb = os.path.join(GOC, 'android', 'build.gradle.kts')
    g = doc(gb)
    if 'jitpack.io' not in g:
        can('        mavenCentral()\n    }\n}' in g, 'không thấy repositories trong android/build.gradle.kts')
        # 1.6.14 Q6: JitPack CHỈ dùng cho NewPipe (chống lẫn thư viện khác từ JitPack)
        g = g.replace('        mavenCentral()\n    }\n}', '        mavenCentral()\n        exclusiveContent {\n            forRepository { maven { url = uri("https://jitpack.io") } }\n            filter { includeGroup("com.github.TeamNewPipe") }\n        }\n    }\n}', 1)
        ghi(gb, g)
    # máy build ít RAM vẫn chạy được
    gp = os.path.join(GOC, 'android', 'gradle.properties')
    ghi(gp, re.sub(r'org\.gradle\.jvmargs=.*', 'org.gradle.jvmargs=-Xmx3G -XX:MaxMetaspaceSize=1G\nkotlin.daemon.jvmargs=-Xmx1536m', re.sub(r'\nkotlin\.daemon\.jvmargs=.*', '', doc(gp))))


def kotlin():
    dich = os.path.join(APP, 'src/main/kotlin', GOI)
    os.makedirs(dich, exist_ok=True)
    for f in os.listdir(os.path.join(NATIVE, 'kotlin')):
        shutil.copy(os.path.join(NATIVE, 'kotlin', f), os.path.join(dich, f))


    # 1.6.5: mã Java lấy từ NewPipe (YoutubeHttpDataSource)
    java = os.path.join(APP, 'src/main/java', GOI)
    os.makedirs(java, exist_ok=True)
    for f in os.listdir(os.path.join(NATIVE, 'java')):
        shutil.copy(os.path.join(NATIVE, 'java', f), os.path.join(java, f))


def kiem_tra_kotlin():
    dich = os.path.join(APP, 'src/test/kotlin', GOI)
    os.makedirs(dich, exist_ok=True)
    for f in os.listdir(os.path.join(NATIVE, 'test_kotlin')):
        shutil.copy(os.path.join(NATIVE, 'test_kotlin', f), os.path.join(dich, f))
    # mẫu dữ liệu cho bài kiểm tra (vd câu trả lời thật của YouTube)
    shutil.copytree(os.path.join(NATIVE, 'test_res'), os.path.join(APP, 'src/test/resources'), dirs_exist_ok=True)


def icon():
    res = os.path.join(NATIVE, 'res')
    for d in os.listdir(res):
        nguon = os.path.join(res, d)
        if os.path.isdir(nguon):
            shutil.copytree(nguon, os.path.join(APP, 'src/main/res', d), dirs_exist_ok=True)


if __name__ == '__main__':
    manifest(); gradle(); kotlin(); kiem_tra_kotlin(); icon()
    print('chinh_android: xong')
