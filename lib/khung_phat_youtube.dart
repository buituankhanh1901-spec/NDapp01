// KHUNG PHÁT THẬT: trình phát YouTube chính thức (IFrame Player API) qua thư viện youtube_player
// (pub.dev/packages/youtube_player, giấy phép BSD-3). Thư viện tự gửi định danh app nên không bị lỗi 153.
// Phụ đề, nút của app nằm NGOÀI khung video (quy định của YouTube không cho đè lên trình phát).
import 'dart:async';
import 'package:flutter/widgets.dart';
import 'package:youtube_player/youtube_player.dart';
import 'hop_den.dart';
import 'trinh_phat.dart';

/// 1.6.6.2: trình phát báo lúc phát hết video (để tự phát video tiếp theo).
abstract class BaoHet {
  Stream<void> get ketThuc;
}

class KhungPhatYoutube implements KhungPhat, BaoHet {
  final YoutubePlayerController _c;

  KhungPhatYoutube(String id, int batDauMs)
      : _c = YoutubePlayerController.fromVideoId(
          videoId: id,
          autoPlay: true,
          startSeconds: (batDauMs ~/ 1000).toDouble(),
          onLoadError: (e) => HopDen.loi('Trình phát không tải được: $e'),
        );

  @override
  Widget khung() => YoutubePlayer(controller: _c, keepAlive: true);

  @override
  Stream<int> get viTriMs => _c.videoStateStream.map((s) => s.position.inMilliseconds);

  @override
  Stream<void> get ketThuc => _c.stream.map((v) => v.playerState == PlayerState.ended).distinct().where((h) => h).map((_) {});

  @override
  Stream<String> get loi => _c.stream.map((v) => v.hasError ? v.error.name : '').distinct();

  @override
  void tuaToi(int ms) {
    _c.seekTo(seconds: ms / 1000, allowSeekAhead: true);
    _c.playVideo();
  }

  @override
  void datAmLuong(int phanTram) => _c.setVolume(phanTram.clamp(0, 100));

  @override
  void dong() => _c.close();
}

/// Mặc định của app.
KhungPhat taoKhungYoutube(String id, int batDauMs) => KhungPhatYoutube(id, batDauMs);
