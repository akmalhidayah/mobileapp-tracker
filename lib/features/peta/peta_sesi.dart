import 'dart:math' as math;

import 'package:flutter_map/flutter_map.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/app_scope.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_radius.dart';
import '../../core/theme/app_space.dart';
import '../../core/theme/app_text.dart';
import '../../core/theme/app_ukuran.dart';
import '../../core/utils/geo.dart';
import '../../core/widgets/komponen.dart';
import '../../data/dummy/dummy_data.dart';
import '../../data/models/area_kerja.dart';
import '../../data/models/snapshot_sesi.dart';
import '../../data/models/status_perjalanan.dart';
import '../sesi_aktif/sambutan_sesi_aktif.dart';
import 'kontrol_peta.dart';

abstract final class KonfigurasiPeta {
  static const tileUrl = String.fromEnvironment(
    'TILE_URL',
    defaultValue: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
  );
  static const satelitTileUrl = String.fromEnvironment(
    'SATELIT_TILE_URL',
    defaultValue:
        'https://server.arcgisonline.com/ArcGIS/rest/services/World_Imagery/MapServer/tile/{z}/{y}/{x}',
  );
  static const tanpaTile = bool.fromEnvironment('TANPA_TILE');
}

class PetaMini extends StatelessWidget {
  const PetaMini({
    super.key,
    required this.snapshot,
    required this.tileGagal,
    required this.onPerbesar,
  });
  final SnapshotSesi snapshot;
  final bool tileGagal;
  final VoidCallback onPerbesar;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: AppSpace.s12),
    child: ClipRRect(
      borderRadius: AppRadius.brKartu,
      child: SizedBox(
        height: AppUkuran.petaMini,
        child: PetaSesi(
          snapshot: snapshot,
          tileGagal: tileGagal,
          onPerbesar: onPerbesar,
        ),
      ),
    ),
  );
}

class PetaSesi extends StatefulWidget {
  const PetaSesi({
    super.key,
    required this.snapshot,
    required this.tileGagal,
    this.penuh = false,
    this.onPerbesar,
    this.paddingKontrol = EdgeInsets.zero,
    this.tampilkanKredit = true,
    this.tampilkanRadarSambutan = false,
  });
  final SnapshotSesi snapshot;
  final bool tileGagal, penuh;
  final VoidCallback? onPerbesar;
  final EdgeInsets paddingKontrol;
  final bool tampilkanKredit;
  final bool tampilkanRadarSambutan;
  @override
  State<PetaSesi> createState() => PetaSesiState();
}

class PetaSesiState extends State<PetaSesi> {
  static final _garisArea = StrokePattern.dashed(segments: const [6, 4]);

  // Lunakkan warna tile saja; rute, ikon, dan status tetap kontras.
  static const _warnaRingkas = ColorFilter.matrix(<double>[
    // R, G, B, A, terang
    0.51, 0.32, 0.03, 0, 34,
    0.10, 0.73, 0.03, 0, 34,
    0.10, 0.32, 0.44, 0, 32,
    0, 0, 0, 1, 0,
  ]);

  final _controller = MapController();
  bool _siap = false, _ikuti = true, _gagal = false;
  bool _legendaTerbuka = false, _putarIkutiArah = false;
  bool _pemilihGayaMiniTerbuka = false;
  double _rotasiDerajat = 0;
  double? _arahTrukTerakhir;
  int _percobaan = 0;
  bool get mengikuti => _ikuti;
  double get rotasiDerajat => _rotasiDerajat;

  double? _hitungArahTruk(
    SnapshotSesi s,
    AreaKerja areaMuat,
    AreaKerja areaBongkar,
  ) {
    final p = s.posisi;
    if (p == null) return null;
    if (p.arah > 0) {
      _arahTrukTerakhir = p.arah % 360;
      return _arahTrukTerakhir;
    }
    for (var i = s.jejak.length - 1; i >= 0; i--) {
      final acuan = s.jejak[i].posisi;
      if (jarakMeter(acuan, p.posisi) >= 2.0) {
        _arahTrukTerakhir = arahDerajat(acuan, p.posisi);
        return _arahTrukTerakhir;
      }
    }
    if (_arahTrukTerakhir != null) return _arahTrukTerakhir;
    final menujuBongkar =
        s.status == StatusPerjalanan.bermuatan ||
        s.status == StatusPerjalanan.diDumping;
    final tujuan = menujuBongkar ? areaBongkar.posisi : areaMuat.posisi;
    if (jarakMeter(p.posisi, tujuan) >= 5.0) {
      return arahDerajat(p.posisi, tujuan);
    }
    return 0;
  }

  @override
  void didUpdateWidget(PetaSesi oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.tileGagal && !widget.tileGagal) {
      _gagal = false;
      _percobaan++;
    }
    if (widget.snapshot.posisi != oldWidget.snapshot.posisi && _ikuti) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _pusatkan();
      });
    }
  }

  void _pusatkan() {
    final p = widget.snapshot.posisi;
    if (!_siap || p == null) return;
    _controller.move(p.posisi, _controller.camera.zoom);
    if (_putarIkutiArah && widget.penuh) {
      final state = AppScope.baca(context);
      final arah = _hitungArahTruk(
        widget.snapshot,
        state.areaMuat,
        state.areaBongkar,
      );
      if (arah != null) {
        _controller.rotate(-arah);
      }
    }
  }

  void _ketukKompas(double? arahTruk) {
    if (!widget.penuh) {
      widget.onPerbesar?.call();
      return;
    }
    if (_rotasiDerajat.abs() > 1.0 || _putarIkutiArah) {
      setState(() {
        _putarIkutiArah = false;
        _rotasiDerajat = 0;
      });
      if (_siap) _controller.rotate(0);
    } else if (arahTruk != null) {
      setState(() {
        _ikuti = true;
        _putarIkutiArah = true;
        _rotasiDerajat = -arahTruk;
      });
      if (_siap) {
        _pusatkan();
        _controller.rotate(-arahTruk);
      }
    }
  }

  void _pilihGaya(GayaPetaDasar gaya) {
    final state = AppScope.baca(context);
    setState(() {
      _gagal = false;
      _pemilihGayaMiniTerbuka = false;
      _percobaan++;
    });
    state.modePeta = gaya.kode;
  }

  void ikuti() {
    setState(() => _ikuti = true);
    _pusatkan();
  }

  void seluruhRute() {
    if (!_siap) return;
    setState(() {
      _ikuti = false;
      _putarIkutiArah = false;
      _rotasiDerajat = 0;
    });
    _controller.rotate(0);
    final state = AppScope.baca(context);
    _controller.fitCamera(
      CameraFit.bounds(
        bounds: LatLngBounds.fromPoints([
          ...state.ruteHauling.garis,
          for (final area in state.areaOperasi) ...area.poligon,
        ]),
        padding: EdgeInsets.fromLTRB(
          AppSpace.s32,
          AppSpace.s32 + widget.paddingKontrol.top,
          AppSpace.s32,
          AppSpace.s32 + widget.paddingKontrol.bottom + AppSpace.s24,
        ),
      ),
    );
  }

  void _gagalTile() {
    if (_gagal) return;
    _gagal = true; // latch segera agar banyak callback tidak menjadwalkan rebuild berulang
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _siap = false;
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.snapshot, p = s.posisi;
    final state = AppScope.of(context);
    final gaya = GayaPetaDasar.dariKode(state.modePeta);
    final modeSatelit = gaya == GayaPetaDasar.satelit;
    final rute = state.ruteHauling.garis;
    final warnaVendor = AppColors.warnaTrukPeta(state.supir?.vendor.id);
    final gagal = widget.tileGagal || _gagal || KonfigurasiPeta.tanpaTile;
    final bannerTampil = gagal || p == null || !s.lokasiTersedia;
    final arahTruk = _hitungArahTruk(s, state.areaMuat, state.areaBongkar);
    return LayoutBuilder(
      builder: (context, batas) {
        final offsetAtasPenuh = widget.penuh ? 84.0 : 0.0;
        return Stack(
          fit: StackFit.expand,
          children: [
            FlutterMap(
                  mapController: _controller,
                  options: MapOptions(
                    initialCenter: p?.posisi ?? rute.first,
                    initialZoom: 15,
                    backgroundColor: AppColors.latarLuar,
                    interactionOptions: InteractionOptions(
                      flags: widget.penuh
                          ? InteractiveFlag.all
                          : InteractiveFlag.none,
                    ),
                    onMapReady: () {
                      _siap = true;
                      _pusatkan();
                    },
                    onPositionChanged: (camera, hasGesture) {
                      final bedaRotasi =
                          (camera.rotation - _rotasiDerajat).abs() >= 0.5;
                      if (hasGesture) {
                        final matikanArah =
                            _putarIkutiArah &&
                            (camera.rotation - _rotasiDerajat).abs() >= 2.0;
                        if ((_ikuti || matikanArah || bedaRotasi) && mounted) {
                          setState(() {
                            _ikuti = false;
                            if (matikanArah) _putarIkutiArah = false;
                            _rotasiDerajat = camera.rotation;
                          });
                        }
                      } else if (bedaRotasi && mounted) {
                        setState(() => _rotasiDerajat = camera.rotation);
                      }
                    },
                  ),
                  children: [
                    if (!gagal)
                      ImageFiltered(
                        imageFilter: _warnaRingkas,
                        enabled: gaya == GayaPetaDasar.ringkas,
                        child: TileLayer(
                          key: ValueKey('${gaya.kode}-$_percobaan'),
                          urlTemplate: modeSatelit
                              ? KonfigurasiPeta.satelitTileUrl
                              : KonfigurasiPeta.tileUrl,
                          maxNativeZoom: modeSatelit ? 18 : 19,
                          maxZoom: 19,
                          userAgentPackageName:
                              'com.tonasa.tracker.aplikasi_supir',
                          panBuffer: 0,
                          errorTileCallback: (_, _, _) {
                            if (modeSatelit && mounted) {
                              WidgetsBinding.instance.addPostFrameCallback((_) {
                                if (mounted) {
                                  AppScope.baca(context).modePeta =
                                      GayaPetaDasar.jalan.kode;
                                }
                              });
                            } else {
                              _gagalTile();
                            }
                          },
                        ),
                      ),
                    PolygonLayer(
                      polygons: [
                        for (final (area, warna) in state.areaOperasi.map(
                          (area) => (
                            area,
                            area.jenis == JenisArea.muat
                                ? AppColors.sukses
                                : AppColors.titikBongkar,
                          ),
                        ))
                          Polygon(
                            points: area.poligon,
                            color: warna.withValues(alpha: modeSatelit ? .22 : .14),
                            borderColor: warna,
                            borderStrokeWidth: 2,
                            pattern: _garisArea,
                          ),
                      ],
                    ),
                    PolylineLayer(
                      polylines: [
                        for (final jalur in [
                          rute,
                          ...DummyData.cabangRuteHauling,
                        ])
                          Polyline(
                            points: jalur,
                            color: AppColors.ruteGaris,
                            strokeWidth: AppUkuran.ruteTengah,
                            borderColor: AppColors.ruteDasar,
                            borderStrokeWidth: 2,
                          ),
                        if (s.jejak.length > 1)
                          Polyline(
                            points: s.jejak.map((t) => t.posisi).toList(),
                            color: modeSatelit
                                ? AppColors.jejakSatelit
                                : AppColors.jejak,
                            strokeWidth: AppUkuran.jejak,
                            borderColor: modeSatelit
                                ? AppColors.permukaan
                                : AppColors.transparan,
                            borderStrokeWidth: modeSatelit ? 1.2 : 0,
                          ),
                      ],
                    ),
                    if (p != null)
                      CircleLayer(
                        circles: [
                          CircleMarker(
                            point: p.posisi,
                            radius: p.akurasi,
                            useRadiusInMeter: true,
                            color: AppColors.isiAkurasi,
                            borderColor: AppColors.aksenTeks,
                            borderStrokeWidth: 1,
                          ),
                        ],
                      ),
                    MarkerLayer(
                      markers: [
                        for (final (lokasi, jenis, warna) in [
                          (DummyData.titikMuat, 'Muat', AppColors.sukses),
                          (
                            DummyData.titikBongkar,
                            'Bongkar',
                            AppColors.titikBongkar,
                          ),
                        ])
                          Marker(
                            point: lokasi.posisi,
                            width: AppUkuran.ikonBesar,
                            height: AppUkuran.ikonBesar,
                            alignment: Alignment.topCenter,
                            child: Tooltip(
                              message: '$jenis · ${lokasi.nama}',
                              child: Icon(
                                Icons.location_on_rounded,
                                color: warna,
                                size: AppUkuran.ikonBesar,
                              ),
                            ),
                          ),
                        if (widget.tampilkanRadarSambutan)
                          Marker(
                            point: p?.posisi ?? rute.first,
                            width: 220,
                            height: 220,
                            child: const GpsRadarPulse(ukuran: 220),
                          ),
                        if (p != null)
                          Marker(
                            point: p.posisi,
                            width: AppUkuran.penandaTruk,
                            height: AppUkuran.penandaTruk,
                            child: _PenandaTruk(
                              snapshot: s,
                              warnaVendor: warnaVendor,
                              sudutLayarDerajat: arahTruk == null
                                  ? null
                                  : (arahTruk + _rotasiDerajat) % 360,
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
                if (widget.penuh)
                  Positioned(
                    top: AppSpace.s8 + widget.paddingKontrol.top,
                    left: AppSpace.s8 + widget.paddingKontrol.left,
                    right: AppSpace.s8 + widget.paddingKontrol.right,
                    child: Wrap(
                      alignment: WrapAlignment.center,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        TombolPeta(
                          label: _ikuti ? 'Mengikuti truk' : 'Ikuti saya',
                          ikon: Icons.my_location_rounded,
                          aktif: _ikuti,
                          onTap: ikuti,
                        ),
                        TombolPeta(
                          label: 'Lihat seluruh rute',
                          ikon: Icons.route_rounded,
                          onTap: seluruhRute,
                        ),
                        PemilihGayaPeta(
                          gaya: gaya,
                          nonaktif:
                              widget.tileGagal || KonfigurasiPeta.tanpaTile,
                          onPilih: _pilihGaya,
                        ),
                      ],
                    ),
                  ),
                if (!bannerTampil || widget.penuh)
                  Positioned(
                    top:
                        (bannerTampil ? 72 : AppSpace.s8) +
                        widget.paddingKontrol.top +
                        offsetAtasPenuh,
                    right: AppSpace.s8 + widget.paddingKontrol.right,
                    child: TombolKompasPeta(
                      rotasiDerajat: _rotasiDerajat,
                      mengikutiArah: _putarIkutiArah,
                      onTap: () => _ketukKompas(arahTruk),
                    ),
                  ),
                Positioned(
                  left: AppSpace.s8 + widget.paddingKontrol.left,
                  right: AppSpace.s8 + widget.paddingKontrol.right,
                  bottom: AppSpace.s8 + widget.paddingKontrol.bottom,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      if (widget.penuh && _legendaTerbuka)
                        LegendaPeta(
                          warnaTruk: warnaVendor,
                          tinggiMaks: batas.maxHeight * .42,
                        ),
                      if (widget.penuh)
                        Semantics(
                          expanded: _legendaTerbuka,
                          child: TombolPeta(
                            label: 'Legenda',
                            ikon: _legendaTerbuka
                                ? Icons.keyboard_arrow_down
                                : Icons.keyboard_arrow_up,
                            aktif: _legendaTerbuka,
                            onTap: () => setState(
                              () => _legendaTerbuka = !_legendaTerbuka,
                            ),
                          ),
                        )
                      else if (widget.onPerbesar != null)
                        Align(
                          alignment: Alignment.centerLeft,
                          child: Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              TombolPeta(
                                label: 'Perbesar peta',
                                ikon: Icons.open_in_full_rounded,
                                onTap: widget.onPerbesar,
                              ),
                              if (!bannerTampil) ...[
                                TombolPeta(
                                  label: 'Mode peta (${gaya.label})',
                                  ikon: modeSatelit
                                      ? Icons.satellite_alt_rounded
                                      : Icons.layers_outlined,
                                  hanyaIkon: true,
                                  aktif:
                                      _pemilihGayaMiniTerbuka || modeSatelit,
                                  onTap: () => setState(
                                    () => _pemilihGayaMiniTerbuka =
                                        !_pemilihGayaMiniTerbuka,
                                  ),
                                ),
                                if (_pemilihGayaMiniTerbuka)
                                  PemilihGayaPeta(
                                    gaya: gaya,
                                    nonaktif:
                                        widget.tileGagal ||
                                        KonfigurasiPeta.tanpaTile,
                                    onPilih: _pilihGaya,
                                  ),
                              ],
                            ],
                          ),
                        ),
                      if (widget.penuh || widget.tampilkanKredit) ...[
                        const SizedBox(height: 4),
                        KreditPeta(satelit: modeSatelit),
                      ],
                    ],
                  ),
                ),
                if (bannerTampil)
                  Positioned(
                    top:
                        AppSpace.s8 +
                        widget.paddingKontrol.top +
                        offsetAtasPenuh,
                    left: AppSpace.s8 + widget.paddingKontrol.left,
                    right: AppSpace.s8 + widget.paddingKontrol.right,
                    child: Container(
                      padding: const EdgeInsets.all(AppSpace.s8),
                      decoration: BoxDecoration(
                        color: AppColors.sesiKacaTerang,
                        borderRadius: AppRadius.brInput,
                        border: Border.all(
                          color: AppColors.sesiGarisKacaTerang,
                        ),
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            p == null
                                ? 'Menunggu posisi GPS.'
                                : !s.lokasiTersedia
                                ? 'Lokasi tidak tersedia. Menampilkan posisi terakhir.'
                                : state.loginDemo
                                ? 'Peta dasar tidak tersedia. Posisi simulasi tetap diperbarui.'
                                : 'Peta dasar belum termuat. Posisi GPS tetap direkam.',
                            style: AppText.mikro,
                          ),
                          if (_gagal && !widget.tileGagal)
                            TombolKecil(
                              'Coba peta lagi',
                              onTap: () => setState(() {
                                _gagal = false;
                                _percobaan++;
                              }),
                            ),
                        ],
                      ),
                    ),
                  ),
              ],
            );
          },
        );
  }
}

class _PenandaTruk extends StatelessWidget {
  const _PenandaTruk({
    required this.snapshot,
    required this.warnaVendor,
    this.sudutLayarDerajat,
  });

  final SnapshotSesi snapshot;
  final Color warnaVendor;
  final double? sudutLayarDerajat;

  @override
  Widget build(BuildContext context) {
    final (warnaTitik, keterangan) = snapshot.lokasiTersedia
        ? (warnaStatusPeta(snapshot.status), snapshot.status.tahap)
        : (AppColors.teksSekunder, 'lokasi terakhir usang');
    final sudutNormal = sudutLayarDerajat == null
        ? null
        : ((sudutLayarDerajat! % 360) + 360) % 360;
    final hadapKiri =
        sudutNormal != null && sudutNormal > 185 && sudutNormal < 355;
    return Semantics(
      image: true,
      label: 'Posisi ${snapshot.nomorTruk}, $keterangan',
      child: Stack(
        alignment: Alignment.center,
        clipBehavior: Clip.none,
        children: [
          SizedBox(
            width: AppUkuran.kotakTrukPeta,
            height: AppUkuran.kotakTrukPeta,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: AppColors.permukaan,
                borderRadius: AppRadius.brKecil,
                border: Border.all(color: warnaVendor, width: 1.2),
                boxShadow: const [
                  BoxShadow(color: AppColors.permukaan, spreadRadius: 1.4),
                ],
              ),
              child: Stack(
                alignment: Alignment.center,
                clipBehavior: Clip.none,
                children: [
                  Transform.flip(
                    flipX: hadapKiri,
                    child: Icon(
                      Icons.local_shipping_outlined,
                      color: warnaVendor,
                      size: AppUkuran.ikonTrukPeta,
                    ),
                  ),
                  Positioned(
                    top: -2.5,
                    right: -2.5,
                    child: Container(
                      width: AppUkuran.titikStatusPeta,
                      height: AppUkuran.titikStatusPeta,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: warnaTitik,
                        border: Border.all(
                          color: AppColors.permukaan,
                          width: 1.5,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (sudutNormal != null)
            Positioned.fill(
              child: IgnorePointer(
                child: Transform.rotate(
                  angle: sudutNormal * math.pi / 180,
                  child: Align(
                    alignment: Alignment.topCenter,
                    child: CustomPaint(
                      size: const Size(20, 13.5),
                      painter: _LukisPanahTruk(warnaVendor),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _LukisPanahTruk extends CustomPainter {
  const _LukisPanahTruk(this.warna);

  final Color warna;

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final panah = Path()
      ..moveTo(cx, 1.0)
      ..lineTo(size.width - 1.2, size.height - 1.0)
      ..lineTo(cx, size.height * 0.72)
      ..lineTo(1.2, size.height - 1.0)
      ..close();
    canvas.drawPath(
      panah,
      Paint()
        ..color = AppColors.permukaan
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.6
        ..strokeJoin = StrokeJoin.round,
    );
    canvas.drawPath(panah, Paint()..color = warna);
  }

  @override
  bool shouldRepaint(covariant _LukisPanahTruk oldDelegate) =>
      oldDelegate.warna != warna;
}
