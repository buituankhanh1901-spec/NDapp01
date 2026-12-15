# 1.6.14 F: luật giữ mã cho R8. Sai ở thư viện nào thì chỉ thêm dòng cho thư viện đó.
# Mã của app (gọi qua MethodChannel bằng tên, hộp đen ghi tên lớp) → giữ nguyên
-keep class com.dichsongngu.** { *; }
# Vosk nhận giọng (JNA gọi bằng phản chiếu)
-keep class com.sun.jna.** { *; }
-keep class * implements com.sun.jna.** { *; }
-keep class org.vosk.** { *; }
# ML Kit dịch: từng hỏng NullPointerException khi R8 bật → giữ cả khối
-keep class com.google.mlkit.** { *; }
-keep class com.google.android.gms.** { *; }
-keep class com.google.android.datatransport.** { *; }
-keep class com.google.firebase.** { *; }
# NewPipe Extractor + Rhino (chạy JavaScript giải mã link YouTube bằng phản chiếu) + jsoup
-keep class org.schabi.newpipe.** { *; }
-keep class org.mozilla.javascript.** { *; }
-keep class org.mozilla.classfile.** { *; }
-keep class org.jsoup.** { *; }
-keep class com.grack.nanojson.** { *; }
# media3 / ExoPlayer giữ theo luật đi kèm thư viện
-keepattributes Signature,*Annotation*,InnerClasses,EnclosingMethod,SourceFile,LineNumberTable
-dontwarn java.awt.**
-dontwarn java.beans.**
-dontwarn javax.script.**
-dontwarn javax.lang.model.**
-dontwarn com.sun.jna.**
-dontwarn org.mozilla.javascript.**
-dontwarn org.jsoup.**
-dontwarn com.google.re2j.**
-dontwarn org.slf4j.**

# 1.9.0: ổ mạng (jcifs-ng + BouncyCastle dùng phản chiếu, nhiều lớp tuỳ chọn không có trên Android)
-keep class jcifs.** { *; }
-keep class org.bouncycastle.** { *; }
-dontwarn jcifs.**
-dontwarn org.bouncycastle.**
-dontwarn javax.servlet.**
-dontwarn org.slf4j.**
-dontwarn com.sun.security.jgss.**
-dontwarn org.ietf.jgss.**
-dontwarn javax.naming.**
