// KHUNG PHÁT KHÔNG QUẢNG CÁO (1.6.5) + TỰ CHUYỂN SANG TRÌNH PHÁT CHÍNH THỨC KHI LỖI.
// Lõi Android (TrinhPhatGoc.kt) phát thẳng luồng YouTube bằng ExoPlayer như app NewPipe; hình vẽ lên Texture của Flutter.
//
// LỖI DỰ KIẾN (bài kiểm tra: test/khung_phat_goc_test.dart):
//  G1 lấy luồng lỗi / phát lỗi → tự chuyển sang trình phát chính thức (youtube_player) ở ĐÚNG chỗ đang xem, ghi hộp đen
//  G2 trình phát chính thức cũng lỗi → báo lỗi cho màn phát (hiện nút mở bằng app YouTube)
//  G3 đóng màn phát khi đang lấy luồng → không phát tiếp ở nền
//  G4 hỏi trạng thái 10 lần/giây; lõi không trả lời (lỗi kênh) → bỏ qua lần đó, không văng
//  G5 đã chuyển sang trình phát chính thức → nút Phát nền báo "không dùng được", Thu nhỏ vẫn dùng được
//  G6 (1.6.6.2) đang phát mà lỗi 403 (link YouTube hết hạn / bị từ chối) → lấy luồng mới, phát tiếp đúng chỗ (tối đa 2 lần)
//      rồi mới chuyển sang trình phát chính thức (hộp đen 1.6.6.1: 403 sau 59 giây)
//  G7 (1.6.6.2) báo "hết video" một lần cho mỗi lần hết (cả trình phát không quảng cáo lẫn trình phát chính thức)
//  A6 (1.7.3) chọn độ nét: danh sách đúng những gì video có; đổi độ nét → lấy luồng lại, phát tiếp đúng chỗ
import 'dart:async';
import 'package:flutter/material.dart';
import 'dong_co.dart';
import 'hop_den.dart';
import 'tai_khoan.dart';
import 'khung_phat_youtube.dart';
import 'trinh_phat.dart';

/// Các việc thêm mà trình phát không quảng cáo làm được (khung giả trong bài kiểm tra không cần có).
abstract class KhungPhatThem {
  bool get laGoc; // false = đang dùng trình phát chính thức
  bool get dangChay;
  bool get nen;
  Size get coHinh; // kích thước hình (0 = chưa biết)
  void chay(bool co);
  Future<bool> datNen(bool co); // false = không dùng được (G5)
  Future<String> thuNho();
  bool get daHet; // 1.6.6: phát hết video (để phát video kế trong hàng chờ)
  void tocDo(double t); // 1.6.6
}

/// 1.7.3.4: tổng thời lượng trình phát báo (0 = chưa biết) — video không có số giây sẵn (Shorts, mở bằng link).
abstract class CoThoiLuong {
  int get tongMs;
}

/// A6: trình phát chọn được độ nét (chỉ trình phát không quảng cáo).
abstract class CoDoNet {
  /// Độ nét người dùng chọn cho cả phiên (0 = Tự động, tối đa 1080p).
  static final chon = ValueNotifier<int>(0);
  List<int> get doNet; // chiều cao các độ nét video có, cao nhất trước
  int get caoPhat; // độ nét đang phát
  Future<void> doiDoNet(int cao);
}

/// Cầu nối lõi. Tách ra để bài kiểm tra thay bằng lõi giả.
abstract class LoiPhatGoc {
  Future<Map> mo(String id, int ms);
  Future<Map?> trangThai();
  void tua(int ms);
  void chay(bool co);
  void amLuong(int p);
  Future<void> nen(bool co);
  Future<String> thuNho(int rong, int cao);
  void dong();
  void tocDo(double t);
}

class LoiPhatThat implements LoiPhatGoc {
  /// 1.9.9 L12: video của trình phát này — lệnh đóng gửi kèm, lõi chỉ đóng nếu đang là video đó
  /// (lệnh đóng tới muộn của video cũ không được tắt nhầm video mới).
  LoiPhatThat([this.vid = '', this.luot = 0]);
  final String vid;
  final int luot; // số lượt mở (tăng dần) — lõi chỉ đóng nếu đúng lượt đang mở
  @override
  Future<Map> mo(String id, int ms) async => (await DongCo.kenh.invokeMethod<Map>('pgMo', {'id': id, 'ms': ms, if (luot > 0) 'luot': luot})) ?? const {'ok': false, 'loi': 'không trả lời'};
  @override
  Future<Map?> trangThai() => DongCo.kenh.invokeMethod<Map>('pgTrangThai');
  @override
  void tua(int ms) => DongCo.kenh.invokeMethod('pgTua', {'ms': ms});
  @override
  void chay(bool co) => DongCo.kenh.invokeMethod('pgChay', {'co': co});
  @override
  void amLuong(int p) => DongCo.kenh.invokeMethod('pgAmLuong', {'phanTram': p});
  @override
  Future<void> nen(bool co) => DongCo.kenh.invokeMethod('pgNen', {'co': co});
  @override
  Future<String> thuNho(int rong, int cao) async => (await DongCo.kenh.invokeMethod<String>('thuNho', {'rong': rong, 'cao': cao})) ?? 'khongHoTro';
  @override
  void dong() => DongCo.kenh.invokeMethod('pgDong', luot > 0 ? {'id': vid, 'luot': luot} : null);
  @override
  void tocDo(double t) => DongCo.kenh.invokeMethod('pgTocDo', {'tocDo': t});
}

/// 1.7.4.1: máy chủ video bắt "xác minh không phải robot" (chặn theo mạng/IP, mọi app bên thứ ba đều gặp).
///  BC1 gặp lần đầu → chờ 1,5 giây thử lại 1 lần   BC2 vẫn bị → báo 'biChan', KHÔNG chuyển sang trình phát nhúng
///  (trình phát nhúng cũng chỉ hiện trang bắt đăng nhập)   BC3 thuLai() để thử lại sau khi đổi mạng
/// 1.9.12: video chỉ hội viên kênh mới xem được (NewPipe: PaidContentException "only available for members").
bool laChiHoiVien(String loi) => loi.contains('PaidContent') || loi.toLowerCase().contains('members of the channel');

bool laBiChan(String l) {
  final t = l.toLowerCase();
  return t.contains('not a bot') || t.contains('confirm you') || t.contains('confirm that you') || t.contains('biChan'.toLowerCase());
}

class KhungPhatTuDong implements KhungPhat, KhungPhatThem, BaoHet, CoDoNet, CoThoiLuong {
  final String id;
  int _soLanBiChan = 0;
  bool _daThuTk = false; // 1.7.6 BC4
  final LoiPhatGoc loi_;
  final TaoKhungPhat taoDuPhong;
  final Duration nhip;

  final _viTri = StreamController<int>.broadcast();
  final _loi = StreamController<String>.broadcast();
  final _ketThuc = StreamController<void>.broadcast();
  int _soLanLayLai = 0;
  final _doi = ValueNotifier<int>(0); // đổi khung / đổi kích thước → vẽ lại
  KhungPhat? _duPhong;
  final List<StreamSubscription> _nghe = [];
  Timer? _hoi;
  bool _dong = false;
  static int _dem = 0; // L12: số lượt tạo trình phát
  final int _so;
  int? _tex;
  int _ms = 0;
  int _am = 100;
  bool _chay = false;
  bool _nen = false;
  bool _het = false;
  double _tocDo = 1;
  Size _co = Size.zero;
  List<int> _doNet = const [];
  int _caoPhat = 0;
  int _tongMs = 0;
  @override
  int get tongMs => _tongMs;

  /// Kết quả mở: 'cao' = độ nét luồng; trạng thái: 'caoPhat' = độ nét luồng ('cao' ở đó là cỡ hình).
  void _docDoNet(Map r, {required bool laKetQuaMo}) {
    final d = r['doNet'];
    if (d is List && d.isNotEmpty) _doNet = [for (final x in d) (x as num).toInt()];
    final c = (laKetQuaMo ? r['cao'] : r['caoPhat']) as num?;
    if (c != null && c > 0) _caoPhat = c.toInt();
  }

  @override
  List<int> get doNet => _doNet;
  @override
  int get caoPhat => _caoPhat;

  @override
  Future<void> doiDoNet(int cao) async {
    if (_dong || _duPhong != null) return;
    CoDoNet.chon.value = cao;
    HopDen.thaoTac('Đổi độ nét: ${cao == 0 ? 'Tự động' : '${cao}p'} ở ${_ms ~/ 1000}s');
    try {
      await DongCo.kenh.invokeMethod('pgDoNet', {'cao': cao});
    } catch (e) {
      HopDen.loi('Đổi độ nét: $e');
      return;
    }
    _hoi?.cancel();
    final dangChay = _chay;
    await _mo(_ms); // lấy luồng mới đúng độ nét, phát tiếp đúng chỗ
    if (!dangChay && !_dong && _duPhong == null) loi_.chay(false);
  }

  KhungPhatTuDong(this.id, int batDauMs, {LoiPhatGoc? loi, this.taoDuPhong = taoKhungYoutube, this.nhip = const Duration(milliseconds: 100)})
      : _so = ++_dem,
        loi_ = loi ?? LoiPhatThat(id, _dem) {
    _ms = batDauMs;
    _mo(batDauMs);
  }

  Future<void> _mo(int ms) async {
    final t0 = DateTime.now();
    Map r;
    try {
      r = await loi_.mo(id, ms);
    } catch (e) {
      r = {'ok': false, 'loi': '$e'};
    }
    if (_dong) {
      // G3. 1.9.9 L12: đã có trình phát khác mở sau (video khác, hoặc mở lại đúng video này) → không gửi lệnh đóng tới muộn
      if (_so == _dem) loi_.dong();
      return;
    }
    if (r['ok'] != true) {
      final l = '${r['loi']}';
      if (laBiChan(l)) {
        if (_soLanBiChan < 1) {
          _soLanBiChan++; // BC1
          HopDen.ghi('TT', 'Máy chủ video bắt xác minh → thử lại sau 1,5 giây');
          await Future<void>.delayed(const Duration(milliseconds: 1500));
          if (!_dong) await _mo(ms);
          return;
        }
        // 1.7.6 BC4: đã đăng nhập Google (chế độ "Khi bị chặn") → thử lại một lần bằng tài khoản,
        // vẫn bị chặn → trình phát chính thức (WebView dùng chung cookie nên đã đăng nhập sẵn)
        final tk = TaiKhoan.ban;
        if (tk.daDangNhap && !_daThuTk) {
          _daThuTk = true;
          _loi.add('thuTk');
          if (tk.cheDo == CheDoTk.khiBiChan) {
            HopDen.ghi('TT', 'Bị chặn → thử lại bằng tài khoản');
            await tk.thuBangTk(true);
            try {
              await _mo(ms);
            } finally {
              await tk.thuBangTk(false);
            }
            return;
          }
          HopDen.ghi('TT', 'Bị chặn dù đã gửi tài khoản → trình phát chính thức (đã đăng nhập)');
          _chuyen('bị chặn, dùng trình phát chính thức có tài khoản');
          return;
        }
        if (tk.daDangNhap) {
          HopDen.ghi('TT', 'Tài khoản vẫn bị chặn → trình phát chính thức (đã đăng nhập)');
          _chuyen('bị chặn, dùng trình phát chính thức có tài khoản');
          return;
        }
        HopDen.loi('Máy chủ video bắt xác minh với mạng này: $l'); // BC2
        _loi.add('biChan');
        return;
      }
      // 1.9.12: video chỉ dành cho hội viên kênh → không ai phát được nếu chưa là hội viên. Trước đây chuyển sang
      //  trình phát chính thức → hiện màn tiếng Anh "Members-only content" và đứng đó. Giờ: báo bằng tiếng Việt,
      //  2,5 giây sau coi như hết video → đang phát danh sách thì tự sang video kế tiếp.
      if (laChiHoiVien(l)) {
        HopDen.loi('Video chỉ dành cho hội viên kênh → bỏ qua');
        _loi.add('hoiVien');
        Future<void>.delayed(const Duration(milliseconds: 2500), () {
          if (!_dong) _ketThuc.add(null);
        });
        return;
      }
      _chuyen('lấy luồng: $l');
      return;
    }
    _tex = (r['tex'] as num?)?.toInt();
    if (_daThuTk) _loi.add(''); // 1.7.6: thử bằng tài khoản thành công → bỏ chữ "Thử bằng tài khoản"
    _docDoNet(r, laKetQuaMo: true);
    HopDen.ghi('TT', 'Trình phát không quảng cáo mở sau ${DateTime.now().difference(t0).inMilliseconds}ms');
    loi_.amLuong(_am);
    loi_.tocDo(_tocDo); // 1.9.9 L5: gửi cả 1x — trình phát dùng chung còn giữ tốc độ của video trước
    _doi.value++;
    _hoi = Timer.periodic(nhip, (_) => _hoiTrangThai());
  }

  bool _dangHoi = false;

  Future<void> _hoiTrangThai() async {
    if (_dong || _duPhong != null || _dangHoi) return; // lần hỏi trước chưa xong thì bỏ lần này (không chồng)
    Map? s;
    _dangHoi = true;
    try {
      s = await loi_.trangThai();
    } catch (_) {
      return; // G4
    } finally {
      _dangHoi = false;
    }
    if (s == null || _dong || _duPhong != null) return;
    final l = (s['loi'] as String?) ?? '';
    if (l.isNotEmpty) {
      if (l.contains('403') && _soLanLayLai < 2) {
        _layLai(l); // G6
      } else {
        _chuyen('khi phát: $l');
      }
      return;
    }
    _chay = s['chay'] == true;
    final het = s['het'] == true;
    if (het && !_het) _ketThuc.add(null); // G7
    _het = het;
    _nen = s['nen'] == true;
    _docDoNet(s, laKetQuaMo: false);
    final tg = (s['tong'] as num?)?.toInt() ?? 0;
    if (tg > 0) _tongMs = tg;
    final co = Size(((s['rong'] as num?) ?? 0).toDouble(), ((s['cao'] as num?) ?? 0).toDouble());
    if (co != _co) {
      _co = co;
      _doi.value++;
    }
    final ms = ((s['ms'] as num?) ?? 0).toInt();
    _ms = ms;
    _viTri.add(ms);
  }

  /// BC3: thử lại (vd sau khi đổi Wi-Fi / 4G).
  Future<void> thuLai() async {
    if (_dong || _duPhong != null) return;
    _soLanBiChan = 0;
    _daThuTk = false;
    _hoi?.cancel();
    _loi.add('');
    HopDen.thaoTac('Thử lại phát video');
    await _mo(_ms);
  }

  /// G6: lấy luồng mới ở đúng chỗ đang xem.
  void _layLai(String lyDo) {
    _soLanLayLai++;
    _hoi?.cancel();
    HopDen.ghi('TT', 'Trình phát không quảng cáo lỗi ($lyDo) → lấy luồng mới lần $_soLanLayLai ở ${_ms ~/ 1000}s');
    _mo(_ms);
  }

  /// G1: chuyển sang trình phát chính thức, phát tiếp đúng chỗ.
  void _chuyen(String lyDo) {
    if (_duPhong != null || _dong) return;
    _hoi?.cancel();
    HopDen.loi('Trình phát không quảng cáo lỗi ($lyDo) → chuyển sang trình phát chính thức ở ${_ms ~/ 1000}s');
    loi_.dong();
    final k = taoDuPhong(id, _ms);
    _duPhong = k;
    k.datAmLuong(_am);
    _nghe.add(k.viTriMs.listen((ms) {
      _ms = ms;
      _viTri.add(ms);
    }));
    _nghe.add(k.loi.listen(_loi.add)); // G2
    if (k is BaoHet) _nghe.add((k as BaoHet).ketThuc.listen((_) => _ketThuc.add(null)));
    _chay = true;
    _doi.value++;
    _loi.add(''); // 1.7.6: xoá trạng thái cũ (thuTk / biChan) khi đã sang trình phát chính thức
  }

  @override
  bool get laGoc => _duPhong == null;
  @override
  bool get dangChay => _chay;
  @override
  bool get nen => _nen;
  @override
  Size get coHinh => _co;
  @override
  bool get daHet => _het;
  @override
  Stream<void> get ketThuc => _ketThuc.stream;

  @override
  void tocDo(double t) {
    _tocDo = t;
    if (_duPhong == null && _tex != null) loi_.tocDo(t);
  }

  @override
  Widget khung() => ValueListenableBuilder<int>(
        valueListenable: _doi,
        builder: (_, __, ___) {
          final d = _duPhong;
          if (d != null) return d.khung();
          final tl = _co.width > 0 && _co.height > 0 ? _co.width / _co.height : 16 / 9;
          return AspectRatio(
            aspectRatio: tl,
            child: ColoredBox(
              color: Colors.black,
              child: _tex == null
                  ? const Center(child: SizedBox(width: 28, height: 28, child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white70)))
                  : Texture(key: const Key('texturePhatGoc'), textureId: _tex!),
            ),
          );
        },
      );

  @override
  Stream<int> get viTriMs => _viTri.stream;
  @override
  Stream<String> get loi => _loi.stream;

  @override
  void tuaToi(int ms) {
    if (_dong) return; // 1.9.9 L13: khung đã đóng không được điều khiển lõi đang phát video khác
    _ms = ms;
    final d = _duPhong;
    if (d != null) return d.tuaToi(ms);
    loi_.tua(ms);
    loi_.chay(true);
  }

  @override
  void datAmLuong(int phanTram) {
    _am = phanTram;
    final d = _duPhong;
    if (d != null) return d.datAmLuong(phanTram);
    if (_tex != null) loi_.amLuong(phanTram);
  }

  @override
  void chay(bool co) {
    if (_dong) return; // 1.9.9 L13
    _chay = co;
    if (_duPhong == null) loi_.chay(co);
    _doi.value++;
  }

  @override
  Future<bool> datNen(bool co) async {
    if (_duPhong != null) return false; // G5
    await loi_.nen(co);
    _nen = co;
    return true;
  }

  @override
  Future<String> thuNho() => loi_.thuNho(_co.width > 0 ? _co.width.round() : 16, _co.height > 0 ? _co.height.round() : 9);

  @override
  void dong() {
    if (_dong) return;
    _dong = true;
    _hoi?.cancel();
    for (final s in _nghe) {
      s.cancel();
    }
    _duPhong?.dong();
    if (_duPhong == null) loi_.dong();
    _viTri.close();
    _loi.close();
    _ketThuc.close();
  }
}

/// Mặc định của app từ 1.6.5: không quảng cáo, lỗi thì tự về trình phát chính thức.
KhungPhat taoKhungTuDong(String id, int batDauMs) => KhungPhatTuDong(id, batDauMs);

/// Khung mà màn phát dùng khi không được truyền khung riêng (bài kiểm tra đặt thành khung giả).
TaoKhungPhat taoKhungMacDinh = taoKhungTuDong;
