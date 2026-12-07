import AVFoundation
import CoreLocation
import Flutter
import UIKit
import UserNotifications

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    UIDevice.current.isBatteryMonitoringEnabled = true
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "TrackerPelacakanIos") {
      PengelolaPelacakanIos.shared.daftarkanChannel(messenger: registrar.messenger())
    }
  }
}

// MARK: - Model Data Lokal iOS

private struct DataTitikIos: Codable {
  let sessionId: String
  let seq: Int
  let waktuMs: Int64
  let lat: Double
  let lon: Double
  let akurasi: Double
  let kecepatan: Double
  let arah: Double
  let baterai: Int
  let dicas: Bool
  var terkirim: Bool
}

private struct DataKejadianIos: Codable {
  let id: Int64
  let sessionId: String
  let waktuMs: Int64
  let jenis: String
  var terkirim: Bool
}

private struct DataSesiIos: Codable {
  let sessionId: String
  let pengemudiId: Int
  var apiOrigin: String
  let trukId: Int
  let nomorTruk: String
  let mulaiMs: Int64
  var selesaiMs: Int64?
  var otomatis: Bool
  var selesaiTerkirim: Bool
  var seqBerikutnya: Int
  var ackTerakhirMs: Int64?
  var statusPerjalanan: String
  var ritase: Int
  var perluDicek: Bool
  var pengingat12Jam: Bool
  var aktif: Bool
  var apiUrl: String
  var rekamBergerakDetik: Int
  var rekamDiamDetik: Int
  var uploadDetik: Int
  var poligonMuat: [[Double]]
  var poligonBongkar: [[Double]]
  var durasiMuatDetik: Int
  var durasiBongkarDetik: Int
  var areaOperasiJson: String?
  var kendalaAktif: String?
  var titik: [DataTitikIos]
  var kejadian: [DataKejadianIos]
}

private struct BerkasPenyimpananIos: Codable {
  var sesi: [DataSesiIos] = []
  var idKejadianBerikutnya: Int64 = 1
  var tokenPerAkun: [String: String] = [:]
}

// MARK: - Mesin Geofence Lokal iOS (Selaras 1:1 dengan Android & Django)

private enum AreaGeofenceIos: Int, Comparable {
  case muat = 0
  case bongkar = 1
  case diLuar = 2

  static func < (lhs: AreaGeofenceIos, rhs: AreaGeofenceIos) -> Bool {
    lhs.rawValue < rhs.rawValue
  }
}

private struct HasilGeofenceIos {
  let status: String
  let ritase: Int
  let perluDicek: Bool
  let transisiPenting: Bool
  let perubahanArea: AreaGeofenceIos?
}

private final class MesinGeofenceIos {
  private struct Zona {
    let jenis: AreaGeofenceIos
    let poligon: [(Double, Double)]
    let durasiDetik: Int64
  }

  private var areaTerpasang: String?
  private var zona: [Zona]
  private(set) var status: String
  private(set) var ritase: Int
  private(set) var perluDicek: Bool

  private var diamSejakMs: Int64?
  private var terakhirMs: Int64?
  private var valid: Bool = false
  private var diLuar: Int = 0
  private var baruSelesaiBongkar: Bool = false
  private var beradaDiDalamSebelumnya: Bool = false
  private var areaNotifikasi: AreaGeofenceIos = .diLuar
  private var luarAreaSebelumnya: Bool = false

  init(
    poligonMuat: [[Double]],
    poligonBongkar: [[Double]],
    durasiMuatDetik: Int,
    durasiBongkarDetik: Int,
    statusAwal: String = "kosong",
    ritaseAwal: Int = 0,
    perluDicekAwal: Bool = false,
    lokasiAwalArea: (Double, Double)? = nil,
    areaOperasiJson: String? = nil
  ) {
    self.areaTerpasang = areaOperasiJson
    if let dariServer = Self.uraiAreaServer(areaOperasiJson) {
      self.zona = dariServer
    } else {
      self.zona = [
        Zona(jenis: .muat, poligon: Self.uraiDaftarPasangan(poligonMuat), durasiDetik: Int64(max(0, durasiMuatDetik))),
        Zona(jenis: .bongkar, poligon: Self.uraiDaftarPasangan(poligonBongkar), durasiDetik: Int64(max(0, durasiBongkarDetik))),
      ]
    }
    self.status = statusAwal
    self.ritase = ritaseAwal
    self.perluDicek = perluDicekAwal
    if let (lat, lon) = lokasiAwalArea {
      self.areaNotifikasi = self.zona.first(where: { Self.dalamPoligon(lat: lat, lon: lon, poligon: $0.poligon) })?.jenis ?? .diLuar
    }
  }

  func perbaruiAreaServer(_ json: String) {
    if json == areaTerpasang { return }
    guard let areaBaru = Self.uraiAreaServer(json) else { return }
    areaTerpasang = json
    zona = areaBaru
    diamSejakMs = nil
    valid = false
  }

  func proses(lat: Double, lon: Double, waktuMs: Int64, akurasi: Double, kecepatan: Double) -> HasilGeofenceIos {
    let statusSebelumnya = status
    let ritaseSebelumnya = ritase

    if let sebelumnya = terakhirMs {
      if waktuMs <= sebelumnya {
        return HasilGeofenceIos(status: status, ritase: ritase, perluDicek: perluDicek, transisiPenting: false, perubahanArea: nil)
      }
      if (waktuMs - sebelumnya) > 600_000 {
        perluDicek = true
      }
      if (waktuMs - sebelumnya) > 180_000 {
        diamSejakMs = nil
      }
    }
    terakhirMs = waktuMs

    guard Self.titikLayak(akurasi: akurasi, kecepatan: kecepatan) else {
      return HasilGeofenceIos(status: status, ritase: ritase, perluDicek: perluDicek, transisiPenting: false, perubahanArea: nil)
    }

    let areaMuat = zona.first(where: { $0.jenis == .muat && Self.dalamPoligon(lat: lat, lon: lon, poligon: $0.poligon) })
    let areaBongkar = zona.first(where: { $0.jenis == .bongkar && Self.dalamPoligon(lat: lat, lon: lon, poligon: $0.poligon) })
    let diMuat = areaMuat != nil
    let diBongkar = areaBongkar != nil
    if !diBongkar {
      baruSelesaiBongkar = false
    }
    let diDalamArea = diMuat || diBongkar
    let transisiArea = diDalamArea != beradaDiDalamSebelumnya
    beradaDiDalamSebelumnya = diDalamArea
    let areaKini: AreaGeofenceIos = diMuat ? .muat : (diBongkar ? .bongkar : .diLuar)

    let perubahanArea: AreaGeofenceIos?
    if areaKini != areaNotifikasi && (diDalamArea || luarAreaSebelumnya) {
      areaNotifikasi = areaKini
      perubahanArea = areaKini
    } else {
      perubahanArea = nil
    }
    luarAreaSebelumnya = !diDalamArea

    if diMuat && (status == "bermuatan" || status == "bongkar") {
      perluDicek = true
      baruSelesaiBongkar = false
      masukTahap("muat", waktuMasukMs: waktuMs)
    }

    switch status {
    case "kosong":
      if diMuat {
        baruSelesaiBongkar = false
        masukTahap("muat", waktuMasukMs: waktuMs)
      } else if diBongkar && !baruSelesaiBongkar {
        perluDicek = true
      }
    case "bermuatan":
      if diBongkar {
        masukTahap("bongkar", waktuMasukMs: waktuMs)
      }
    default:
      break
    }

    if status != "muat" && status != "bongkar" {
      let penting = transisiArea || status != statusSebelumnya || ritase != ritaseSebelumnya
      return HasilGeofenceIos(status: status, ritase: ritase, perluDicek: perluDicek, transisiPenting: penting, perubahanArea: perubahanArea)
    }

    let sedangMuat = status == "muat"
    let areaAktif = sedangMuat ? areaMuat : areaBongkar

    if let areaAktif = areaAktif {
      let durasiMinMs = areaAktif.durasiDetik * 1000
      diLuar = 0
      let awalBerada: Int64
      if let ada = diamSejakMs {
        awalBerada = ada
      } else {
        diamSejakMs = waktuMs
        awalBerada = waktuMs
      }
      if waktuMs - awalBerada >= durasiMinMs {
        if sedangMuat {
          valid = true
        } else {
          ritase += 1
          status = "kosong"
          valid = false
          diamSejakMs = nil
          diLuar = 0
          baruSelesaiBongkar = true
        }
      }
      let penting = transisiArea || status != statusSebelumnya || ritase != ritaseSebelumnya
      return HasilGeofenceIos(status: status, ritase: ritase, perluDicek: perluDicek, transisiPenting: penting, perubahanArea: perubahanArea)
    }

    diamSejakMs = nil
    diLuar += 1
    if diLuar < 2 {
      return HasilGeofenceIos(status: status, ritase: ritase, perluDicek: perluDicek, transisiPenting: transisiArea, perubahanArea: perubahanArea)
    }

    if sedangMuat {
      status = valid ? "bermuatan" : "kosong"
    } else {
      if valid { ritase += 1 }
      status = valid ? "kosong" : "bermuatan"
    }
    valid = false
    diLuar = 0

    let penting = transisiArea || status != statusSebelumnya || ritase != ritaseSebelumnya
    return HasilGeofenceIos(status: status, ritase: ritase, perluDicek: perluDicek, transisiPenting: penting, perubahanArea: perubahanArea)
  }

  private func masukTahap(_ tahapBaru: String, waktuMasukMs: Int64) {
    status = tahapBaru
    diamSejakMs = waktuMasukMs
    valid = false
    diLuar = 0
  }

  static func titikLayak(akurasi: Double, kecepatan: Double) -> Bool {
    akurasi >= 0.0 && akurasi <= 30.0 && abs(kecepatan) <= 45.0
  }

  private static func uraiDaftarPasangan(_ daftar: [[Double]]) -> [(Double, Double)] {
    daftar.compactMap { item in
      guard item.count >= 2 else { return nil }
      let lat = item[0], lon = item[1]
      guard (-90.0...90.0).contains(lat), (-180.0...180.0).contains(lon) else { return nil }
      return (lat, lon)
    }
  }

  private static func uraiAreaServer(_ json: String?) -> [Zona]? {
    guard let json = json, let data = json.data(using: .utf8),
          let arr = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]] else {
      return nil
    }
    var hasil: [Zona] = []
    for item in arr {
      guard let jenisStr = item["jenis"] as? String else { continue }
      let jenis: AreaGeofenceIos
      if jenisStr == "muat" {
        jenis = .muat
      } else if jenisStr == "bongkar" {
        jenis = .bongkar
      } else {
        continue
      }
      guard let mentahPoligon = item["poligon"] as? [[Any]] else { continue }
      var titik: [(Double, Double)] = []
      for p in mentahPoligon {
        if p.count >= 2,
           let lat = (p[0] as? NSNumber)?.doubleValue,
           let lon = (p[1] as? NSNumber)?.doubleValue,
           (-90.0...90.0).contains(lat), (-180.0...180.0).contains(lon) {
          titik.append((lat, lon))
        }
      }
      guard titik.count >= 3, titik.count == mentahPoligon.count else { continue }
      let bawaanDurasi: Int64 = jenis == .bongkar ? 10 : 4
      let durasi = max(0, (item["durasi_minimum_detik"] as? NSNumber)?.int64Value ?? bawaanDurasi)
      hasil.append(Zona(jenis: jenis, poligon: titik, durasiDetik: durasi))
    }
    return hasil.isEmpty ? nil : hasil.sorted(by: { $0.jenis < $1.jenis })
  }

  static func dalamPoligon(lat: Double, lon: Double, poligon: [(Double, Double)]) -> Bool {
    guard poligon.count >= 3 else { return false }
    var diDalam = false
    var j = poligon.count - 1
    for i in 0..<poligon.count {
      let (yi, xi) = poligon[i]
      let (yj, xj) = poligon[j]
      let memotong = ((yi > lat) != (yj > lat)) && (lon < (xj - xi) * (lat - yi) / (yj - yi) + xi)
      if memotong { diDalam.toggle() }
      j = i
    }
    return diDalam
  }
}

// MARK: - Pengelola Pelacakan & Izin Perangkat iOS

final class PengelolaPelacakanIos: NSObject, CLLocationManagerDelegate, FlutterStreamHandler {
  static let shared = PengelolaPelacakanIos()

  private static let jenisKendalaDiizinkan: Set<String> = [
    "antre_muat", "antre_bongkar", "macet", "hujan_lebat",
    "jalan_rusak", "ban_bocoran", "mesin_gangguan", "lainnya",
  ]
  private static let pengingat12JamMs: Int64 = 12 * 60 * 60 * 1000
  private static let batas16JamMs: Int64 = 16 * 60 * 60 * 1000

  private let locationManager = CLLocationManager()
  private let penyuara = AVSpeechSynthesizer()
  private let isoFormatter: ISO8601DateFormatter = {
    let f = ISO8601DateFormatter()
    f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
    return f
  }()

  private var berkas = BerkasPenyimpananIos()
  private var mesinGeofence: MesinGeofenceIos?
  private var eventSink: FlutterEventSink?
  private var callbackIzinLokasi: FlutterResult?
  private var callbackLokasiCuaca: FlutterResult?
  private var timerDetak: Timer?

  private var pengemudiIdAktif: Int?
  private var apiOriginAktif: String = ""
  private var gpsSistemAktif: Bool = true
  private var sedangKirimHttp: Bool = false
  private var gagalKirimTerakhir: Bool = false
  private var jadwalUploadBerikutnyaMs: Int64 = 0
  private var jedaBackoffDetik: Int = 0

  private var waktuTitikTerakhirMs: Int64 = 0
  private var diamSejakMs: Int64?
  private var latTerakhirRekam: Double?
  private var lonTerakhirRekam: Double?
  private var arahTerakhirRekam: Double = 0.0

  private override init() {
    super.init()
    muatBerkas()
    locationManager.delegate = self
    locationManager.desiredAccuracy = kCLLocationAccuracyBestForNavigation
    locationManager.distanceFilter = kCLDistanceFilterNone
    locationManager.pausesLocationUpdatesAutomatically = false
    segarkanStatusGpsSistem()
    pulihkanPelacakanJikaPerlu()
  }

  func daftarkanChannel(messenger: FlutterBinaryMessenger) {
    let kanalPelacakan = FlutterMethodChannel(name: "com.tonasa.tracker/pelacakan", binaryMessenger: messenger)
    kanalPelacakan.setMethodCallHandler { [weak self] call, result in
      self?.tanganiPelacakan(call: call, result: result)
    }

    let kanalAliran = FlutterEventChannel(name: "com.tonasa.tracker/pelacakan_aliran", binaryMessenger: messenger)
    kanalAliran.setStreamHandler(self)

    let kanalPerangkat = FlutterMethodChannel(name: "com.tonasa.tracker/perangkat", binaryMessenger: messenger)
    kanalPerangkat.setMethodCallHandler { [weak self] call, result in
      self?.tanganiPerangkat(call: call, result: result)
    }
  }

  // MARK: - FlutterStreamHandler

  func onListen(withArguments arguments: Any?, eventSink events: @escaping FlutterEventSink) -> FlutterError? {
    self.eventSink = events
    events(bangunSnapshotTerbaru(pengemudiId: pengemudiIdAktif, apiOrigin: apiOriginAktif))
    return nil
  }

  func onCancel(withArguments arguments: Any?) -> FlutterError? {
    self.eventSink = nil
    return nil
  }

  // MARK: - Channel Perangkat & Kesiapan iOS

  private func tanganiPerangkat(call: FlutterMethodCall, result: @escaping FlutterResult) {
    let args = call.arguments as? [String: Any]
    switch call.method {
    case "statusKesiapan", "resetKesiapan":
      kirimStatusKesiapan(ke: result)
    case "aturKesiapan":
      let jenis = (args?["jenis"] as? String) ?? ""
      aturKesiapan(jenis: jenis, result: result)
    case "bukaUrlUnduhan":
      guard let urlStr = args?["url"] as? String,
            let url = URL(string: urlStr),
            url.scheme?.lowercased() == "https" else {
        result(false)
        return
      }
      UIApplication.shared.open(url, options: [:]) { berhasil in
        result(berhasil)
      }
    case "lokasiCuaca":
      ambilLokasiCuaca(result: result)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private var izinLokasiMemadai: Bool {
    let st = locationManager.authorizationStatus
    return st == .authorizedAlways || st == .authorizedWhenInUse
  }

  private func segarkanStatusGpsSistem(selesai: (() -> Void)? = nil) {
    DispatchQueue.global(qos: .userInitiated).async { [weak self] in
      let aktif = CLLocationManager.locationServicesEnabled()
      DispatchQueue.main.async {
        self?.gpsSistemAktif = aktif
        selesai?()
      }
    }
  }

  private func kirimStatusKesiapan(ke result: @escaping FlutterResult) {
    segarkanStatusGpsSistem { [weak self] in
      guard let self = self else { return }
      UNUserNotificationCenter.current().getNotificationSettings { settings in
        let notifSiap = settings.authorizationStatus == .authorized || settings.authorizationStatus == .provisional
        DispatchQueue.main.async {
          result([
            "izinLokasi": self.izinLokasiMemadai,
            "notifikasi": notifSiap,
            "optimasiBaterai": true,
            "mulaiOtomatis": true,
            "gps": self.gpsSistemAktif,
            "opsiPengembang": false,
          ])
        }
      }
    }
  }

  private func aturKesiapan(jenis: String, result: @escaping FlutterResult) {
    switch jenis {
    case "izinLokasi":
      let st = locationManager.authorizationStatus
      if st == .notDetermined {
        callbackIzinLokasi = result
        locationManager.requestWhenInUseAuthorization()
      } else if st == .authorizedWhenInUse {
        locationManager.requestAlwaysAuthorization()
        kirimStatusKesiapan(ke: result)
      } else if st == .denied || st == .restricted {
        bukaPengaturanAplikasi()
        kirimStatusKesiapan(ke: result)
      } else {
        kirimStatusKesiapan(ke: result)
      }
    case "notifikasi":
      UNUserNotificationCenter.current().getNotificationSettings { [weak self] settings in
        guard let self = self else { return }
        if settings.authorizationStatus == .notDetermined {
          UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { _, _ in
            self.kirimStatusKesiapan(ke: result)
          }
        } else if settings.authorizationStatus == .denied {
          DispatchQueue.main.async {
            self.bukaPengaturanAplikasi()
            self.kirimStatusKesiapan(ke: result)
          }
        } else {
          self.kirimStatusKesiapan(ke: result)
        }
      }
    case "gps":
      bukaPengaturanAplikasi()
      kirimStatusKesiapan(ke: result)
    default:
      kirimStatusKesiapan(ke: result)
    }
  }

  private func bukaPengaturanAplikasi() {
    if let url = URL(string: UIApplication.openSettingsURLString) {
      UIApplication.shared.open(url, options: [:], completionHandler: nil)
    }
  }

  private func ambilLokasiCuaca(result: @escaping FlutterResult) {
    guard izinLokasiMemadai else {
      result(nil)
      return
    }
    if let loc = locationManager.location,
       loc.horizontalAccuracy >= 0,
       abs(loc.timestamp.timeIntervalSinceNow) < 1800 {
      result([
        "lat": loc.coordinate.latitude,
        "lon": loc.coordinate.longitude,
      ])
      return
    }
    callbackLokasiCuaca = result
    locationManager.requestLocation()
    DispatchQueue.main.asyncAfter(deadline: .now() + 3.5) { [weak self] in
      guard let self = self, let cb = self.callbackLokasiCuaca else { return }
      self.callbackLokasiCuaca = nil
      if let loc = self.locationManager.location, loc.horizontalAccuracy >= 0 {
        cb(["lat": loc.coordinate.latitude, "lon": loc.coordinate.longitude])
      } else {
        cb(nil)
      }
    }
  }

  // MARK: - Channel Pelacakan Shift iOS

  private func tanganiPelacakan(call: FlutterMethodCall, result: @escaping FlutterResult) {
    let args = (call.arguments as? [String: Any]) ?? [:]
    switch call.method {
    case "ambilStatus":
      let pid = (args["pengemudiId"] as? NSNumber)?.intValue ?? pengemudiIdAktif
      let origin = normalisasiOrigin((args["apiUrl"] as? String) ?? apiOriginAktif)
      pengemudiIdAktif = pid
      apiOriginAktif = origin
      pulihkanPelacakanJikaPerlu()
      result(bangunSnapshotTerbaru(pengemudiId: pid, apiOrigin: origin))

    case "perbaruiKredensial":
      let pid = (args["pengemudiId"] as? NSNumber)?.intValue
      let apiUrl = (args["apiUrl"] as? String) ?? ""
      let token = (args["authToken"] as? String) ?? ""
      let origin = normalisasiOrigin(apiUrl)
      if let pid = pid, pid > 0, !origin.isEmpty, !token.isEmpty {
        pengemudiIdAktif = pid
        apiOriginAktif = origin
        berkas.tokenPerAkun[kunciToken(origin: origin, pengemudiId: pid)] = token
        for i in berkas.sesi.indices where berkas.sesi[i].pengemudiId == pid && berkas.sesi[i].apiOrigin == origin {
          berkas.sesi[i].apiUrl = apiUrl
        }
        simpanBerkas()
        pulihkanPelacakanJikaPerlu()
      }
      result(nil)

    case "bersihkanKonteksAkun":
      let pid = (args["pengemudiId"] as? NSNumber)?.intValue
      let origin = normalisasiOrigin((args["apiUrl"] as? String) ?? "")
      let hapusToken = (args["hapusToken"] as? NSNumber)?.boolValue == true
      if hapusToken, let pid = pid, pid > 0, !origin.isEmpty,
         !adaSesiPerluSinkron(pengemudiId: pid, origin: origin) {
        berkas.tokenPerAkun.removeValue(forKey: kunciToken(origin: origin, pengemudiId: pid))
        simpanBerkas()
      }
      pengemudiIdAktif = nil
      apiOriginAktif = ""
      result(nil)

    case "mulaiShift":
      guard let sessionId = args["sessionId"] as? String, !sessionId.isEmpty,
            let pengemudiId = (args["pengemudiId"] as? NSNumber)?.intValue, pengemudiId > 0,
            let trukId = (args["trukId"] as? NSNumber)?.intValue,
            let nomorTruk = args["nomorTruk"] as? String, !nomorTruk.isEmpty else {
        result(FlutterError(code: "DATA_TIDAK_LENGKAP", message: "Identitas pengemudi atau sesi belum lengkap.", details: nil))
        return
      }
      let apiUrl = (args["apiUrl"] as? String) ?? ""
      let token = (args["authToken"] as? String) ?? ""
      let origin = normalisasiOrigin(apiUrl)
      guard !origin.isEmpty, !token.isEmpty else {
        result(FlutterError(code: "DATA_TIDAK_LENGKAP", message: "Alamat server atau token belum lengkap.", details: nil))
        return
      }
      guard izinLokasiMemadai && gpsSistemAktif else {
        result(FlutterError(code: "LOKASI_BELUM_SIAP", message: "Izin lokasi atau GPS iPhone belum aktif.", details: nil))
        return
      }

      pengemudiIdAktif = pengemudiId
      apiOriginAktif = origin
      berkas.tokenPerAkun[kunciToken(origin: origin, pengemudiId: pengemudiId)] = token

      let mulaiMs = (args["mulaiMs"] as? NSNumber)?.int64Value ?? sekarangMs()
      for i in berkas.sesi.indices where berkas.sesi[i].aktif {
        berkas.sesi[i].aktif = false
        if berkas.sesi[i].selesaiMs == nil {
          berkas.sesi[i].selesaiMs = mulaiMs
        }
      }

      let poligonMuat = Self.uraiPoligonArgumen(args["poligonMuat"])
      let poligonBongkar = Self.uraiPoligonArgumen(args["poligonBongkar"])
      let durasiMuat = (args["durasiMuatDetik"] as? NSNumber)?.intValue ?? 4
      let durasiBongkar = (args["durasiBongkarDetik"] as? NSNumber)?.intValue ?? 10
      let areaJson = args["areaOperasiJson"] as? String

      var kejadianAwal: [DataKejadianIos] = []
      if (args["p2hLayak"] as? NSNumber)?.boolValue == true {
        let idBaru = berkas.idKejadianBerikutnya
        berkas.idKejadianBerikutnya += 1
        kejadianAwal.append(DataKejadianIos(id: idBaru, sessionId: sessionId, waktuMs: mulaiMs, jenis: "pre_trip_ok", terkirim: false))
      }

      let sesiBaru = DataSesiIos(
        sessionId: sessionId,
        pengemudiId: pengemudiId,
        apiOrigin: origin,
        trukId: trukId,
        nomorTruk: nomorTruk,
        mulaiMs: mulaiMs,
        selesaiMs: nil,
        otomatis: false,
        selesaiTerkirim: false,
        seqBerikutnya: 0,
        ackTerakhirMs: nil,
        statusPerjalanan: "kosong",
        ritase: 0,
        perluDicek: false,
        pengingat12Jam: false,
        aktif: true,
        apiUrl: apiUrl,
        rekamBergerakDetik: max(5, (args["rekamBergerakDetik"] as? NSNumber)?.intValue ?? 5),
        rekamDiamDetik: max(15, (args["rekamDiamDetik"] as? NSNumber)?.intValue ?? 120),
        uploadDetik: max(5, (args["uploadDetik"] as? NSNumber)?.intValue ?? 5),
        poligonMuat: poligonMuat,
        poligonBongkar: poligonBongkar,
        durasiMuatDetik: durasiMuat,
        durasiBongkarDetik: durasiBongkar,
        areaOperasiJson: areaJson,
        kendalaAktif: nil,
        titik: [],
        kejadian: kejadianAwal
      )
      berkas.sesi.append(sesiBaru)
      if berkas.sesi.count > 30 {
        berkas.sesi.removeFirst(berkas.sesi.count - 30)
      }
      simpanBerkas()

      waktuTitikTerakhirMs = 0
      diamSejakMs = nil
      latTerakhirRekam = nil
      lonTerakhirRekam = nil
      arahTerakhirRekam = 0.0
      siapkanMesinGeofence(untuk: sesiBaru)
      mulaiPemantauanLokasi()
      ucapkan("Sesi kerja truk \(nomorTruk) dimulai. Hati-hati di jalan.")
      if let loc = locationManager.location, loc.horizontalAccuracy >= 0, abs(loc.timestamp.timeIntervalSinceNow) <= 60 {
        tanganiLokasiBaru(loc, paksaRekamAwal: true)
      }
      picuSinkronisasiSekarang()
      result(bangunSnapshotTerbaru(pengemudiId: pengemudiId, apiOrigin: origin))

    case "selesaiShift":
      let pid = (args["pengemudiId"] as? NSNumber)?.intValue ?? pengemudiIdAktif
      let origin = normalisasiOrigin((args["apiUrl"] as? String) ?? apiOriginAktif)
      let kini = sekarangMs()
      if let idx = indeksSesiAktif(pengemudiId: pid, origin: origin) {
        let nomor = berkas.sesi[idx].nomorTruk
        let rit = berkas.sesi[idx].ritase
        berkas.sesi[idx].aktif = false
        berkas.sesi[idx].selesaiMs = kini
        berkas.sesi[idx].otomatis = false
        simpanBerkas()
        ucapkan("Sesi kerja truk \(nomor) selesai dengan \(rit) ritase.")
      }
      hentikanPemantauanLokasiJikaTidakAktif()
      picuSinkronisasiSekarang()
      result(bangunSnapshotTerbaru(pengemudiId: pid, apiOrigin: origin))

    case "kirimSekarang":
      let pid = (args["pengemudiId"] as? NSNumber)?.intValue ?? pengemudiIdAktif
      let origin = normalisasiOrigin((args["apiUrl"] as? String) ?? apiOriginAktif)
      jedaBackoffDetik = 0
      picuSinkronisasiSekarang()
      result(bangunSnapshotTerbaru(pengemudiId: pid, apiOrigin: origin))

    case "laporKendala":
      let jenis = (args["jenis"] as? String) ?? ""
      guard Self.jenisKendalaDiizinkan.contains(jenis) else {
        result(FlutterError(code: "JENIS_TIDAK_VALID", message: "Jenis kendala lapangan tidak dikenali.", details: nil))
        return
      }
      let pid = (args["pengemudiId"] as? NSNumber)?.intValue ?? pengemudiIdAktif
      let origin = normalisasiOrigin((args["apiUrl"] as? String) ?? apiOriginAktif)
      if let idx = indeksSesiAktif(pengemudiId: pid, origin: origin) {
        let idBaru = berkas.idKejadianBerikutnya
        berkas.idKejadianBerikutnya += 1
        berkas.sesi[idx].kendalaAktif = jenis
        berkas.sesi[idx].kejadian.append(
          DataKejadianIos(
            id: idBaru,
            sessionId: berkas.sesi[idx].sessionId,
            waktuMs: sekarangMs(),
            jenis: "issue_\(jenis)",
            terkirim: false
          )
        )
        simpanBerkas()
        jedaBackoffDetik = 0
        picuSinkronisasiSekarang()
      }
      result(bangunSnapshotTerbaru(pengemudiId: pid, apiOrigin: origin))

    case "reset":
      let pid = (args["pengemudiId"] as? NSNumber)?.intValue ?? pengemudiIdAktif
      let origin = normalisasiOrigin((args["apiUrl"] as? String) ?? apiOriginAktif)
      berkas.sesi.removeAll { sesi in
        (pid == nil || sesi.pengemudiId == pid) && (origin.isEmpty || sesi.apiOrigin == origin)
      }
      simpanBerkas()
      hentikanPemantauanLokasiJikaTidakAktif()
      result(bangunSnapshotTerbaru(pengemudiId: pid, apiOrigin: origin))

    default:
      result(FlutterMethodNotImplemented)
    }
  }

  // MARK: - Pemantauan CoreLocation & Detak Sesi

  private func siapkanMesinGeofence(untuk sesi: DataSesiIos) {
    let titikAcuan = sesi.titik.last(where: { MesinGeofenceIos.titikLayak(akurasi: $0.akurasi, kecepatan: $0.kecepatan) })
    mesinGeofence = MesinGeofenceIos(
      poligonMuat: sesi.poligonMuat,
      poligonBongkar: sesi.poligonBongkar,
      durasiMuatDetik: sesi.durasiMuatDetik,
      durasiBongkarDetik: sesi.durasiBongkarDetik,
      statusAwal: sesi.statusPerjalanan,
      ritaseAwal: sesi.ritase,
      perluDicekAwal: sesi.perluDicek,
      lokasiAwalArea: titikAcuan.map { ($0.lat, $0.lon) },
      areaOperasiJson: sesi.areaOperasiJson
    )
    if let t = titikAcuan {
      latTerakhirRekam = t.lat
      lonTerakhirRekam = t.lon
      arahTerakhirRekam = t.arah
    }
  }

  private func pulihkanPelacakanJikaPerlu() {
    if let idx = berkas.sesi.lastIndex(where: { $0.aktif }) {
      if mesinGeofence == nil {
        siapkanMesinGeofence(untuk: berkas.sesi[idx])
      }
      mulaiPemantauanLokasi()
    } else if berkas.sesi.contains(where: { perluSinkron($0) }) {
      mulaiTimerDetak()
      picuSinkronisasiSekarang()
    }
  }

  private func mulaiPemantauanLokasi() {
    if let modes = Bundle.main.object(forInfoDictionaryKey: "UIBackgroundModes") as? [String],
       modes.contains("location") {
      locationManager.allowsBackgroundLocationUpdates = true
    }
    locationManager.showsBackgroundLocationIndicator = true
    if locationManager.authorizationStatus == .authorizedWhenInUse {
      locationManager.requestAlwaysAuthorization()
    }
    locationManager.startUpdatingLocation()
    mulaiTimerDetak()
  }

  private func hentikanPemantauanLokasiJikaTidakAktif() {
    guard !berkas.sesi.contains(where: { $0.aktif }) else { return }
    locationManager.stopUpdatingLocation()
    locationManager.allowsBackgroundLocationUpdates = false
    locationManager.showsBackgroundLocationIndicator = false
    mesinGeofence = nil
    if !berkas.sesi.contains(where: { perluSinkron($0) }) {
      timerDetak?.invalidate()
      timerDetak = nil
    }
  }

  private func mulaiTimerDetak() {
    guard timerDetak == nil else { return }
    let t = Timer(timeInterval: 1.0, repeats: true) { [weak self] _ in
      self?.detakPerDetik()
    }
    RunLoop.main.add(t, forMode: .common)
    timerDetak = t
  }

  private func detakPerDetik() {
    let kini = sekarangMs()
    if let idx = berkas.sesi.lastIndex(where: { $0.aktif }) {
      let durasiMs = kini - berkas.sesi[idx].mulaiMs
      if durasiMs >= Self.batas16JamMs {
        berkas.sesi[idx].aktif = false
        berkas.sesi[idx].selesaiMs = kini
        berkas.sesi[idx].otomatis = true
        simpanBerkas()
        kirimNotifikasiLokal(judul: "Sesi ditutup otomatis (16 jam)", isi: "Batas durasi shift 16 jam tercapai.")
        hentikanPemantauanLokasiJikaTidakAktif()
        pancarkanSnapshot()
        picuSinkronisasiSekarang()
        return
      }
      if durasiMs >= Self.pengingat12JamMs && !berkas.sesi[idx].pengingat12Jam {
        berkas.sesi[idx].pengingat12Jam = true
        simpanBerkas()
        kirimNotifikasiLokal(judul: "Pengingat durasi shift 12 jam", isi: "Sesi kerja telah berjalan 12 jam. Jangan lupa akhiri sesi setelah selesai.")
      }
      if kini >= jadwalUploadBerikutnyaMs {
        picuSinkronisasiSekarang()
      }
      pancarkanSnapshot()
    } else if berkas.sesi.contains(where: { perluSinkron($0) }) {
      if kini >= jadwalUploadBerikutnyaMs {
        picuSinkronisasiSekarang()
      }
    } else if !sedangKirimHttp {
      timerDetak?.invalidate()
      timerDetak = nil
    }
  }

  func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
    if let cb = callbackIzinLokasi {
      callbackIzinLokasi = nil
      if manager.authorizationStatus == .authorizedWhenInUse {
        manager.requestAlwaysAuthorization()
      }
      kirimStatusKesiapan(ke: cb)
    }
    pancarkanSnapshot()
  }

  func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
    if let cb = callbackLokasiCuaca {
      callbackLokasiCuaca = nil
      cb(nil)
    }
  }

  func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
    guard let lokasi = locations.last else { return }
    if let cb = callbackLokasiCuaca, lokasi.horizontalAccuracy >= 0 {
      callbackLokasiCuaca = nil
      cb(["lat": lokasi.coordinate.latitude, "lon": lokasi.coordinate.longitude])
    }
    tanganiLokasiBaru(lokasi, paksaRekamAwal: false)
  }

  private func tanganiLokasiBaru(_ lokasi: CLLocation, paksaRekamAwal: Bool) {
    guard let idx = berkas.sesi.lastIndex(where: { $0.aktif }) else { return }
    guard lokasi.horizontalAccuracy >= 0 else { return }

    #if !DEBUG
    if #available(iOS 15.0, *) {
      if lokasi.sourceInformation?.isSimulatedBySoftware == true {
        let kini = sekarangMs()
        let idBaru = berkas.idKejadianBerikutnya
        berkas.idKejadianBerikutnya += 1
        berkas.sesi[idx].kejadian.append(DataKejadianIos(id: idBaru, sessionId: berkas.sesi[idx].sessionId, waktuMs: kini, jenis: "mock_location", terkirim: false))
        berkas.sesi[idx].perluDicek = true
        berkas.sesi[idx].aktif = false
        berkas.sesi[idx].selesaiMs = kini
        berkas.sesi[idx].otomatis = true
        simpanBerkas()
        kirimNotifikasiLokal(judul: "Sesi Dihentikan — Lokasi Palsu!", isi: "Lokasi simulasi terdeteksi pada perangkat.")
        hentikanPemantauanLokasiJikaTidakAktif()
        pancarkanSnapshot()
        picuSinkronisasiSekarang()
        return
      }
    }
    #endif

    let kini = sekarangMs()
    let waktuGpsMs = max(Int64(lokasi.timestamp.timeIntervalSince1970 * 1000.0), berkas.sesi[idx].mulaiMs)
    let kecepatan = lokasi.speed >= 0 ? lokasi.speed : 0.0
    let lat = lokasi.coordinate.latitude
    let lon = lokasi.coordinate.longitude

    let berpindah: Bool
    if let latLama = latTerakhirRekam, let lonLama = lonTerakhirRekam {
      let jarak = CLLocation(latitude: latLama, longitude: lonLama).distance(from: lokasi)
      berpindah = jarak >= 8.0
    } else {
      berpindah = true
    }

    if kecepatan <= 0.8 && !berpindah {
      if diamSejakMs == nil { diamSejakMs = kini }
    } else {
      diamSejakMs = nil
    }

    let sedangDiZona = mesinGeofence?.status == "muat" || mesinGeofence?.status == "bongkar"
    let modeIdle = !sedangDiZona && (diamSejakMs.map { kini - $0 >= 120_000 } ?? false)
    let targetDetik = modeIdle ? berkas.sesi[idx].rekamDiamDetik : berkas.sesi[idx].rekamBergerakDetik
    let targetMs = Int64(targetDetik) * 1000

    if !paksaRekamAwal && waktuTitikTerakhirMs > 0 && (kini - waktuTitikTerakhirMs) < max(3_000, targetMs - 2_000) {
      return
    }

    let latSebelumnya = latTerakhirRekam
    let lonSebelumnya = lonTerakhirRekam
    waktuTitikTerakhirMs = kini
    latTerakhirRekam = lat
    lonTerakhirRekam = lon

    let arah: Double
    if lokasi.course >= 0 {
      arah = lokasi.course
      arahTerakhirRekam = arah
    } else if let lat1 = latSebelumnya, let lon1 = lonSebelumnya,
              CLLocation(latitude: lat1, longitude: lon1).distance(from: lokasi) >= 2.0 {
      arah = Self.hitungArahDerajat(lat1: lat1, lon1: lon1, lat2: lat, lon2: lon)
      arahTerakhirRekam = arah
    } else {
      arah = arahTerakhirRekam
    }

    let (bat, cas) = statusBateraiIphone()
    let seq = berkas.sesi[idx].seqBerikutnya
    berkas.sesi[idx].seqBerikutnya += 1

    let titikBaru = DataTitikIos(
      sessionId: berkas.sesi[idx].sessionId,
      seq: seq,
      waktuMs: waktuGpsMs,
      lat: lat,
      lon: lon,
      akurasi: lokasi.horizontalAccuracy,
      kecepatan: kecepatan,
      arah: arah,
      baterai: bat,
      dicas: cas,
      terkirim: false
    )
    berkas.sesi[idx].titik.append(titikBaru)

    if mesinGeofence == nil {
      siapkanMesinGeofence(untuk: berkas.sesi[idx])
    }
    let ritaseLama = berkas.sesi[idx].ritase
    if let hasil = mesinGeofence?.proses(lat: lat, lon: lon, waktuMs: waktuGpsMs, akurasi: lokasi.horizontalAccuracy, kecepatan: kecepatan) {
      berkas.sesi[idx].statusPerjalanan = hasil.status
      berkas.sesi[idx].ritase = max(berkas.sesi[idx].ritase, hasil.ritase)
      berkas.sesi[idx].perluDicek = berkas.sesi[idx].perluDicek || hasil.perluDicek
      if let area = hasil.perubahanArea {
        switch area {
        case .muat:
          kirimNotifikasiLokal(judul: "\(berkas.sesi[idx].nomorTruk) · Area Muat", isi: "Memasuki Area Pemuatan Clinker.")
          ucapkan("Memasuki area muat.")
        case .bongkar:
          kirimNotifikasiLokal(judul: "\(berkas.sesi[idx].nomorTruk) · Area Bongkar", isi: "Memasuki Area Pembongkaran Clinker.")
          ucapkan("Memasuki area bongkar.")
        case .diLuar:
          break
        }
      }
      if berkas.sesi[idx].ritase > ritaseLama {
        let totalRit = berkas.sesi[idx].ritase
        kirimNotifikasiLokal(judul: "Ritase ke-\(totalRit) tercatat", isi: "Pembongkaran selesai. Status kembali Kosong.")
        ucapkan("Ritase ke-\(totalRit) selesai tercatat.")
      }
      if hasil.transisiPenting {
        jedaBackoffDetik = 0
        picuSinkronisasiSekarang()
      }
    }
    simpanBerkas()
    pancarkanSnapshot()
  }

  // MARK: - Sinkronisasi HTTP ke Server Django

  func picuSinkronisasiSekarang() {
    guard !sedangKirimHttp else { return }
    guard let idx = berkas.sesi.firstIndex(where: { perluSinkron($0) }) else { return }
    let sesi = berkas.sesi[idx]
    guard let token = berkas.tokenPerAkun[kunciToken(origin: sesi.apiOrigin, pengemudiId: sesi.pengemudiId)],
          !token.isEmpty else {
      return
    }

    sedangKirimHttp = true
    pancarkanSnapshot()

    let titikPending = Array(sesi.titik.filter { !$0.terkirim }.prefix(250))
    let kejadianPending = Array(sesi.kejadian.filter { !$0.terkirim }.prefix(100))

    if !titikPending.isEmpty || !kejadianPending.isEmpty {
      kirimPaketTitikHttp(sesi: sesi, token: token, titik: titikPending, kejadian: kejadianPending)
    } else if !sesi.aktif, let selesaiMs = sesi.selesaiMs, !sesi.selesaiTerkirim {
      kirimSelesaiShiftHttp(sesi: sesi, token: token, selesaiMs: selesaiMs)
    } else {
      sedangKirimHttp = false
      pancarkanSnapshot()
    }
  }

  private func kirimPaketTitikHttp(
    sesi: DataSesiIos,
    token: String,
    titik: [DataTitikIos],
    kejadian: [DataKejadianIos]
  ) {
    let urlStr = sesi.apiUrl.trimmingCharacters(in: CharacterSet(charactersIn: "/")) + "/api/v1/tracks/"
    guard let url = URL(string: urlStr) else {
      selesaiSinkronGagal()
      return
    }

    let versi = (Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String) ?? "1.0.11"
    let pointsPayload: [[String: Any]] = titik.map { item in
      [
        "seq": item.seq,
        "t": isoString(dariMs: item.waktuMs),
        "lat": item.lat,
        "lon": item.lon,
        "acc": (item.akurasi * 100).rounded() / 100,
        "spd": (item.kecepatan * 100).rounded() / 100,
        "brg": (item.arah * 10).rounded() / 10,
        "bat": item.baterai,
        "chg": item.dicas,
      ]
    }
    var body: [String: Any] = [
      "session_id": sesi.sessionId,
      "truck_id": sesi.trukId,
      "app_version": versi,
      "points": pointsPayload,
    ]
    if !kejadian.isEmpty {
      body["events"] = kejadian.map { ev in
        [
          "t": isoString(dariMs: ev.waktuMs),
          "type": ev.jenis,
        ]
      }
    }

    guard let jsonData = try? JSONSerialization.data(withJSONObject: body) else {
      selesaiSinkronGagal()
      return
    }

    var req = URLRequest(url: url, timeoutInterval: 15)
    req.httpMethod = "POST"
    req.setValue("application/json", forHTTPHeaderField: "Accept")
    req.setValue("application/json; charset=utf-8", forHTTPHeaderField: "Content-Type")
    req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
    req.httpBody = jsonData

    URLSession.shared.dataTask(with: req) { [weak self] data, response, error in
      DispatchQueue.main.async {
        guard let self = self else { return }
        guard error == nil,
              let http = response as? HTTPURLResponse,
              http.statusCode == 200,
              let data = data,
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let ackSeq = (json["ack_seq"] as? NSNumber)?.intValue else {
          self.selesaiSinkronGagal()
          return
        }

        let idKejadianTerkirim = Set(kejadian.map(\.id))
        if let idx = self.berkas.sesi.firstIndex(where: { $0.sessionId == sesi.sessionId }) {
          for i in self.berkas.sesi[idx].titik.indices where self.berkas.sesi[idx].titik[i].seq <= ackSeq {
            self.berkas.sesi[idx].titik[i].terkirim = true
          }
          self.berkas.sesi[idx].kejadian.removeAll { idKejadianTerkirim.contains($0.id) }
          if self.berkas.sesi[idx].titik.count > 240 {
            let belum = self.berkas.sesi[idx].titik.filter { !$0.terkirim }
            let sudah = self.berkas.sesi[idx].titik.filter { $0.terkirim }.suffix(200)
            self.berkas.sesi[idx].titik = (belum + sudah).sorted(by: { $0.seq < $1.seq })
          }

          self.berkas.sesi[idx].ackTerakhirMs = self.sekarangMs()
          if let stServer = json["status"] as? String, !stServer.isEmpty {
            self.berkas.sesi[idx].statusPerjalanan = stServer
          }
          if let ritServer = (json["ritase"] as? NSNumber)?.intValue {
            self.berkas.sesi[idx].ritase = max(self.berkas.sesi[idx].ritase, ritServer)
          }
          if (json["perlu_dicek"] as? NSNumber)?.boolValue == true {
            self.berkas.sesi[idx].perluDicek = true
          }
          if let cfg = json["config"] as? [String: Any] {
            if let rm = (cfg["record_moving_s"] as? NSNumber)?.intValue {
              self.berkas.sesi[idx].rekamBergerakDetik = max(5, rm)
            }
            if let ri = (cfg["record_idle_s"] as? NSNumber)?.intValue {
              self.berkas.sesi[idx].rekamDiamDetik = max(15, ri)
            }
            if let up = (cfg["upload_s"] as? NSNumber)?.intValue {
              self.berkas.sesi[idx].uploadDetik = max(5, up)
            }
          }
          if let areas = json["areas"],
             let areasData = try? JSONSerialization.data(withJSONObject: areas),
             let areasStr = String(data: areasData, encoding: .utf8) {
            self.berkas.sesi[idx].areaOperasiJson = areasStr
            if self.berkas.sesi[idx].aktif {
              self.mesinGeofence?.perbaruiAreaServer(areasStr)
            }
          }
          let uploadIntervalS = self.berkas.sesi[idx].uploadDetik
          self.simpanBerkas()
          self.sedangKirimHttp = false
          self.gagalKirimTerakhir = false
          self.jedaBackoffDetik = 0
          self.jadwalUploadBerikutnyaMs = self.sekarangMs() + Int64(uploadIntervalS) * 1000
          self.pancarkanSnapshot()

          if self.perluSinkron(self.berkas.sesi[idx]) {
            self.picuSinkronisasiSekarang()
          }
        } else {
          self.sedangKirimHttp = false
          self.pancarkanSnapshot()
        }
      }
    }.resume()
  }

  private func kirimSelesaiShiftHttp(sesi: DataSesiIos, token: String, selesaiMs: Int64) {
    let urlStr = sesi.apiUrl.trimmingCharacters(in: CharacterSet(charactersIn: "/")) + "/api/v1/driver/shifts/stop/"
    guard let url = URL(string: urlStr) else {
      selesaiSinkronGagal()
      return
    }
    let body: [String: Any] = [
      "session_id": sesi.sessionId,
      "selesai": isoString(dariMs: selesaiMs),
      "otomatis": sesi.otomatis,
    ]
    guard let jsonData = try? JSONSerialization.data(withJSONObject: body) else {
      selesaiSinkronGagal()
      return
    }

    var req = URLRequest(url: url, timeoutInterval: 15)
    req.httpMethod = "POST"
    req.setValue("application/json", forHTTPHeaderField: "Accept")
    req.setValue("application/json; charset=utf-8", forHTTPHeaderField: "Content-Type")
    req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
    req.httpBody = jsonData

    URLSession.shared.dataTask(with: req) { [weak self] _, response, error in
      DispatchQueue.main.async {
        guard let self = self else { return }
        guard error == nil,
              let http = response as? HTTPURLResponse,
              (http.statusCode == 200 || http.statusCode == 204 || http.statusCode == 404) else {
          self.selesaiSinkronGagal()
          return
        }
        if let idx = self.berkas.sesi.firstIndex(where: { $0.sessionId == sesi.sessionId }) {
          self.berkas.sesi[idx].selesaiTerkirim = true
          self.simpanBerkas()
        }
        self.sedangKirimHttp = false
        self.gagalKirimTerakhir = false
        self.jedaBackoffDetik = 0
        self.hentikanPemantauanLokasiJikaTidakAktif()
        self.pancarkanSnapshot()
      }
    }.resume()
  }

  private func selesaiSinkronGagal() {
    sedangKirimHttp = false
    gagalKirimTerakhir = true
    jedaBackoffDetik = jedaBackoffDetik == 0 ? 5 : min(60, jedaBackoffDetik * 2)
    jadwalUploadBerikutnyaMs = sekarangMs() + Int64(jedaBackoffDetik) * 1000
    pancarkanSnapshot()
  }

  // MARK: - Payload Snapshot & Utilitas

  private func pancarkanSnapshot() {
    guard let sink = eventSink else { return }
    sink(bangunSnapshotTerbaru(pengemudiId: pengemudiIdAktif, apiOrigin: apiOriginAktif))
  }

  private func bangunSnapshotTerbaru(pengemudiId: Int?, apiOrigin: String) -> [String: Any] {
    let origin = normalisasiOrigin(apiOrigin)
    guard let pid = pengemudiId, pid > 0, !origin.isEmpty else {
      return [
        "terkini": NSNull(),
        "riwayat": [[String: Any]](),
      ]
    }
    let kini = sekarangMs()
    let (bat, cas) = statusBateraiIphone()
    let semuaSesi = berkas.sesi.filter { $0.pengemudiId == pid && $0.apiOrigin == origin }
    let sesiTerkini = semuaSesi.last
    let riwayat = semuaSesi.filter { !$0.aktif }.map {
      petaSnapshotSesi($0, sekarangMs: kini, sertakanJejak: false, baterai: bat, dicas: cas)
    }
    let terkiniMap: Any = sesiTerkini.map {
      petaSnapshotSesi($0, sekarangMs: kini, sertakanJejak: true, baterai: bat, dicas: cas)
    } ?? NSNull()

    return [
      "pengemudiId": pid,
      "apiOrigin": origin,
      "terkini": terkiniMap,
      "areaOperasiJson": sesiTerkini?.areaOperasiJson ?? NSNull(),
      "riwayat": riwayat,
    ]
  }

  private func petaSnapshotSesi(
    _ sesi: DataSesiIos,
    sekarangMs kini: Int64,
    sertakanJejak: Bool,
    baterai: Int,
    dicas: Bool
  ) -> [String: Any] {
    let waktuAkhir = sesi.aktif ? max(kini, sesi.mulaiMs) : (sesi.selesaiMs ?? kini)
    let durasiDetik = max(0, (waktuAkhir - sesi.mulaiMs) / 1000)
    let belumTerkirim = sesi.titik.filter { !$0.terkirim }.count
    let titikTerkirim = max(0, sesi.seqBerikutnya - belumTerkirim)
    let jejakTerbatas = Array(sesi.titik.suffix(sertakanJejak ? 200 : 1))
    let posisiTerakhir: Any = jejakTerbatas.last.map(petaTitik) ?? NSNull()
    let selesaiTerkonfirmasi = sesi.selesaiMs == nil || sesi.selesaiTerkirim

    return [
      "sessionId": sesi.sessionId,
      "pengemudiId": sesi.pengemudiId,
      "nomorTruk": sesi.nomorTruk,
      "aktif": sesi.aktif,
      "waktuMs": waktuAkhir,
      "durasiDetik": durasiDetik,
      "posisi": posisiTerakhir,
      "jejak": sertakanJejak ? jejakTerbatas.map(petaTitik) : [[String: Any]](),
      "status": sesi.statusPerjalanan,
      "ritase": sesi.ritase,
      "belumTerkirim": belumTerkirim,
      "titikTerkirim": titikTerkirim,
      "kirimTerakhirMs": sesi.ackTerakhirMs ?? NSNull(),
      "gpsAktif": gpsSistemAktif,
      "izinLokasi": izinLokasiMemadai,
      "baterai": baterai,
      "sedangDicas": dicas,
      "sedangKirim": sedangKirimHttp,
      "gagalKirim": gagalKirimTerakhir,
      "pengingat12Jam": sesi.pengingat12Jam,
      "otomatis": sesi.otomatis,
      "perluDicek": sesi.perluDicek,
      "selesaiTerkonfirmasi": selesaiTerkonfirmasi,
      "opsiPengembangAktif": false,
      "lokasiPalsu": false,
      "kendalaAktif": sesi.kendalaAktif ?? NSNull(),
    ]
  }

  private func petaTitik(_ t: DataTitikIos) -> [String: Any] {
    [
      "sessionId": t.sessionId,
      "seq": t.seq,
      "waktuMs": t.waktuMs,
      "lat": t.lat,
      "lon": t.lon,
      "akurasi": t.akurasi,
      "kecepatan": t.kecepatan,
      "arah": t.arah,
    ]
  }

  private func statusBateraiIphone() -> (Int, Bool) {
    let level = UIDevice.current.batteryLevel
    let persen = level >= 0 ? min(100, max(0, Int((level * 100.0).rounded()))) : 100
    let st = UIDevice.current.batteryState
    let cas = st == .charging || st == .full
    return (persen, cas)
  }

  private func kirimNotifikasiLokal(judul: String, isi: String) {
    let konten = UNMutableNotificationContent()
    konten.title = judul
    konten.body = isi
    konten.sound = .default
    let req = UNNotificationRequest(identifier: UUID().uuidString, content: konten, trigger: nil)
    UNUserNotificationCenter.current().add(req, withCompletionHandler: nil)
  }

  private func ucapkan(_ teks: String) {
    try? AVAudioSession.sharedInstance().setCategory(.playback, options: [.duckOthers, .mixWithOthers])
    try? AVAudioSession.sharedInstance().setActive(true)
    let utt = AVSpeechUtterance(string: teks)
    utt.voice = AVSpeechSynthesisVoice(language: "id-ID")
    utt.rate = AVSpeechUtteranceDefaultSpeechRate
    penyuara.speak(utt)
  }

  private func indeksSesiAktif(pengemudiId: Int?, origin: String) -> Int? {
    berkas.sesi.lastIndex { sesi in
      sesi.aktif && (pengemudiId == nil || sesi.pengemudiId == pengemudiId) && (origin.isEmpty || sesi.apiOrigin == origin)
    }
  }

  private func perluSinkron(_ sesi: DataSesiIos) -> Bool {
    if sesi.titik.contains(where: { !$0.terkirim }) { return true }
    if sesi.kejadian.contains(where: { !$0.terkirim }) { return true }
    if !sesi.aktif && sesi.selesaiMs != nil && !sesi.selesaiTerkirim { return true }
    return false
  }

  private func adaSesiPerluSinkron(pengemudiId: Int, origin: String) -> Bool {
    berkas.sesi.contains { $0.pengemudiId == pengemudiId && $0.apiOrigin == origin && perluSinkron($0) }
  }

  private func kunciToken(origin: String, pengemudiId: Int) -> String {
    "\(origin)|\(pengemudiId)"
  }

  private func normalisasiOrigin(_ mentah: String) -> String {
    guard let comps = URLComponents(string: mentah.trimmingCharacters(in: .whitespacesAndNewlines)),
          let scheme = comps.scheme?.lowercased(),
          let host = comps.host?.lowercased(), !host.isEmpty else {
      return ""
    }
    if let port = comps.port {
      return "\(scheme)://\(host):\(port)"
    }
    return "\(scheme)://\(host)"
  }

  private func sekarangMs() -> Int64 {
    Int64(Date().timeIntervalSince1970 * 1000.0)
  }

  private func isoString(dariMs ms: Int64) -> String {
    isoFormatter.string(from: Date(timeIntervalSince1970: Double(ms) / 1000.0))
  }

  private static func uraiPoligonArgumen(_ mentah: Any?) -> [[Double]] {
    guard let luar = mentah as? [Any] else { return [] }
    return luar.compactMap { item in
      guard let pasangan = item as? [Any], pasangan.count >= 2,
            let lat = (pasangan[0] as? NSNumber)?.doubleValue,
            let lon = (pasangan[1] as? NSNumber)?.doubleValue else {
        return nil
      }
      return [lat, lon]
    }
  }

  private static func hitungArahDerajat(lat1: Double, lon1: Double, lat2: Double, lon2: Double) -> Double {
    let r1 = lat1 * .pi / 180.0
    let r2 = lat2 * .pi / 180.0
    let dLon = (lon2 - lon1) * .pi / 180.0
    let y = sin(dLon) * cos(r2)
    let x = cos(r1) * sin(r2) - sin(r1) * cos(r2) * cos(dLon)
    let deg = atan2(y, x) * 180.0 / .pi
    return (deg + 360.0).truncatingRemainder(dividingBy: 360.0)
  }

  // MARK: - Persistensi JSON Atomik

  private var urlBerkasPenyimpanan: URL {
    let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
    try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    return dir.appendingPathComponent("tracker_sesi_ios_v1.json")
  }

  private func muatBerkas() {
    guard let data = try? Data(contentsOf: urlBerkasPenyimpanan),
          let muatan = try? JSONDecoder().decode(BerkasPenyimpananIos.self, from: data) else {
      return
    }
    berkas = muatan
  }

  private func simpanBerkas() {
    guard let data = try? JSONEncoder().encode(berkas) else { return }
    try? data.write(to: urlBerkasPenyimpanan, options: .atomic)
  }
}
