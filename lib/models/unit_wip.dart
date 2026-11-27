import 'package:cloud_firestore/cloud_firestore.dart';

/// Kategori pembayaran unit. Menentukan jalur: cash tidak melewati
/// Staf Asuransi, asuransi melewatinya.
class KategoriUnit {
  static const cash = 'cash';
  static const asuransi = 'asuransi';

  /// Dokumen lama (sebelum field kategori ada) dianggap asuransi, karena
  /// semua unit lama memang memakai alur status SPK.
  static const fallback = asuransi;

  static String label(String kategori) =>
      kategori == cash ? 'Cash' : 'Asuransi';
}

/// Metode asuransi: pelanggan membawa SPK dari asuransi atau tidak.
class MetodeAsuransi {
  static const denganSpk = 'dengan_spk';
  static const tanpaSpk = 'tanpa_spk';

  static String label(String metode) =>
      metode == denganSpk ? 'Bawa SPK' : 'Tanpa SPK';
}

class UnitWip {
  final String id; // Firestore document ID
  final String noWO;
  final String tipeKendaraan;

  /// Tanggal + jam masuk dalam satu nilai (jam dipakai juga oleh aging C4).
  final DateTime tanggalMasuk;
  final String kategori; // KategoriUnit.cash | KategoriUnit.asuransi
  final String? metodeAsuransi; // MetodeAsuransi.*, null jika kategori cash
  final String namaPelanggan;
  final String noTelepon;
  final String alamat;
  final String keluhanPelanggan;
  final String perintahPerbaikan;

  /// Hanya target, tidak mengikat dan tidak ikut perhitungan SMART.
  final DateTime? targetSelesai;

  /// PDF SPK dan nomor klaim (hanya untuk kategori asuransi + bawa SPK).
  final String? spkFileUrl;
  final String? spkFileName;
  final String? noClaim;

  final int jumlahPanel; // C1 (Cost)
  final String
  statusSparepart; // 'ready' | 'order_eo' | 'back_order' -> C2 (Benefit)
  final String statusSpkAsuransi; // 'disetujui' | 'proses_klaim' | 'bermasalah' -> C3 (Benefit)
  final String? statusSparepartUpdatedBy;
  final String? statusSpkAsuransiUpdatedBy;
  final double estimasiBiaya; // C5 (Cost)
  final String statusPengerjaan; // 'menunggu' | 'sedang_dikerjakan' | 'selesai'
  final String createdBy;
  final DateTime updatedAt;

  const UnitWip({
    required this.id,
    required this.noWO,
    required this.tipeKendaraan,
    required this.tanggalMasuk,
    this.kategori = KategoriUnit.fallback,
    this.metodeAsuransi,
    this.namaPelanggan = '',
    this.noTelepon = '',
    this.alamat = '',
    this.keluhanPelanggan = '',
    this.perintahPerbaikan = '',
    this.targetSelesai,
    this.spkFileUrl,
    this.spkFileName,
    this.noClaim,
    required this.jumlahPanel,
    required this.statusSparepart,
    required this.statusSpkAsuransi,
    this.statusSparepartUpdatedBy,
    this.statusSpkAsuransiUpdatedBy,
    required this.estimasiBiaya,
    required this.statusPengerjaan,
    required this.createdBy,
    required this.updatedAt,
  });

  bool get isCash => kategori == KategoriUnit.cash;
  bool get isAsuransi => kategori == KategoriUnit.asuransi;

  /// Status SPK awal saat SA menyimpan unit baru.
  /// - Asuransi + bawa SPK  -> 'disetujui' (SPK sudah di tangan)
  /// - Asuransi tanpa SPK   -> 'proses_klaim'
  /// - Cash                 -> 'disetujui' (tidak ada SPK yang ditunggu,
  ///   jadi unit tidak tertahan di syarat "siap dikerjakan")
  static String statusSpkAwal(String kategori, String? metodeAsuransi) {
    if (kategori == KategoriUnit.asuransi &&
        metodeAsuransi != MetodeAsuransi.denganSpk) {
      return 'proses_klaim';
    }
    return 'disetujui';
  }

  /// Unit yang ditangani Staf Asuransi: asuransi tanpa SPK (data lama yang
  /// belum punya metode ikut dihitung di sini).
  bool get perluStafAsuransi =>
      isAsuransi && metodeAsuransi != MetodeAsuransi.denganSpk;

  /// Unit masuk antrean Partman setelah SPK disetujui. Cash dan bawa SPK
  /// sudah 'disetujui' sejak disimpan, jadi langsung masuk.
  bool get masukPartman => statusSpkAsuransi == 'disetujui';

  /// C4 (Benefit): durasi antrean/aging dalam hari, dihitung real-time
  int get agingHari {
    final now = DateTime.now();
    return now.difference(tanggalMasuk).inDays;
  }

  int get nilaiC2 {
    switch (statusSparepart) {
      case 'ready':
        return 5;
      case 'order_eo':
        return 3;
      case 'back_order':
        return 1;
      default:
        throw ArgumentError(
          'statusSparepart tidak dikenali: $statusSparepart (unit: $noWO). '
          'Cek kesesuaian dengan whitelist di firestore.rules.',
        );
    }
  }

  int get nilaiC3 {
    switch (statusSpkAsuransi) {
      case 'disetujui':
        return 5;
      case 'proses_klaim':
        return 3;
      case 'bermasalah':
        return 1;
      default:
        throw ArgumentError(
          'statusSpkAsuransi tidak dikenali: $statusSpkAsuransi (unit: $noWO). '
          'Cek kesesuaian dengan whitelist di firestore.rules.',
        );
    }
  }

  /// Factory: bikin instance dari dokumen Firestore.
  factory UnitWip.fromFirestore(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data();
    if (data == null) {
      throw StateError('Dokumen unitWip ${doc.id} kosong/tidak ada data.');
    }
    return UnitWip(
      id: doc.id,
      noWO: data['noWO'] as String,
      tipeKendaraan: data['tipeKendaraan'] as String,
      tanggalMasuk: (data['tanggalMasuk'] as Timestamp).toDate(),
      kategori: (data['kategori'] as String?) ?? KategoriUnit.fallback,
      metodeAsuransi: data['metodeAsuransi'] as String?,
      namaPelanggan: (data['namaPelanggan'] as String?) ?? '',
      noTelepon: (data['noTelepon'] as String?) ?? '',
      alamat: (data['alamat'] as String?) ?? '',
      keluhanPelanggan: (data['keluhanPelanggan'] as String?) ?? '',
      perintahPerbaikan: (data['perintahPerbaikan'] as String?) ?? '',
      targetSelesai: (data['targetSelesai'] as Timestamp?)?.toDate(),
      spkFileUrl: data['spkFileUrl'] as String?,
      spkFileName: data['spkFileName'] as String?,
      noClaim: data['noClaim'] as String?,
      jumlahPanel: (data['jumlahPanel'] as num).toInt(),
      statusSparepart: data['statusSparepart'] as String,
      statusSpkAsuransi: data['statusSpkAsuransi'] as String,
      statusSparepartUpdatedBy: data['statusSparepartUpdatedBy'] as String?,
      statusSpkAsuransiUpdatedBy: data['statusSpkAsuransiUpdatedBy'] as String?,
      estimasiBiaya: (data['estimasiBiaya'] as num).toDouble(),
      statusPengerjaan: data['statusPengerjaan'] as String,
      createdBy: data['createdBy'] as String,
      updatedAt: (data['updatedAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
    );
  }

  /// Konversi balik ke Map, dipakai saat create/update ke Firestore.
  Map<String, dynamic> toFirestore() {
    final data = <String, dynamic>{
      'noWO': noWO,
      'tipeKendaraan': tipeKendaraan,
      'tanggalMasuk': Timestamp.fromDate(tanggalMasuk),
      'kategori': kategori,
      'namaPelanggan': namaPelanggan,
      'noTelepon': noTelepon,
      'alamat': alamat,
      'keluhanPelanggan': keluhanPelanggan,
      'perintahPerbaikan': perintahPerbaikan,
      'jumlahPanel': jumlahPanel,
      'statusSparepart': statusSparepart,
      'statusSpkAsuransi': statusSpkAsuransi,
      'estimasiBiaya': estimasiBiaya,
      'statusPengerjaan': statusPengerjaan,
      'createdBy': createdBy,
      'updatedAt': Timestamp.fromDate(updatedAt),
    };
    if (metodeAsuransi != null) data['metodeAsuransi'] = metodeAsuransi;
    if (targetSelesai != null) {
      data['targetSelesai'] = Timestamp.fromDate(targetSelesai!);
    }
    if (spkFileUrl != null) data['spkFileUrl'] = spkFileUrl;
    if (spkFileName != null) data['spkFileName'] = spkFileName;
    if (noClaim != null) data['noClaim'] = noClaim;
    if (statusSparepartUpdatedBy != null) {
      data['statusSparepartUpdatedBy'] = statusSparepartUpdatedBy;
    }
    if (statusSpkAsuransiUpdatedBy != null) {
      data['statusSpkAsuransiUpdatedBy'] = statusSpkAsuransiUpdatedBy;
    }
    return data;
  }
}