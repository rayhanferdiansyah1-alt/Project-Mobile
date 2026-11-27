import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/unit_wip.dart';
import '../services/unit_wip_repository.dart';
import '../utils/open_url.dart';
import '../utils/wip_format.dart';
import 'feedback.dart';
import 'forms.dart';
import 'motion.dart';
import 'scoring.dart';
import 'status.dart';
import 'theme/app_colors.dart';
import 'theme/app_effects.dart';
import 'theme/app_text.dart';

/// Pasangan label kecil + nilai (mis. "Aging" / "14 hari").
class InfoPair extends StatelessWidget {
  const InfoPair({super.key, required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: AppText.caption),
        const SizedBox(height: 2),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppText.subheading,
        ),
      ],
    );
  }
}

class _VehicleBadge extends StatelessWidget {
  const _VehicleBadge();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 42,
      height: 42,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: AppColors.sageSoft,
        borderRadius: BorderRadius.circular(14),
      ),
      child: const Icon(
        Icons.directions_car_filled_rounded,
        size: 21,
        color: AppColors.brandDeep,
      ),
    );
  }
}

/// Kartu prioritas unit di dashboard Kepala Bengkel. Peringkat teratas
/// ([isHero]) memakai isi sage lembut dan garis aksen.
class PriorityCard extends StatelessWidget {
  const PriorityCard({
    super.key,
    required this.entry,
    required this.unit,
    required this.totalUnit,
    required this.siap,
    required this.isHero,
    required this.color,
    required this.isProcessing,
    required this.onTap,
    required this.onTerbitkanInstruksi,
    required this.onSelesai,
    required this.statusPengerjaan,
  });

  final RankingEntry entry;
  final UnitWip unit;
  final int totalUnit;
  final bool siap;
  final bool isHero;
  final Color color;
  final bool isProcessing;
  final VoidCallback onTap;
  final VoidCallback? onTerbitkanInstruksi;

  /// Dipanggil saat tombol "Selesai" ditekan (unit sedang dikerjakan).
  final VoidCallback? onSelesai;
  final String statusPengerjaan;

  @override
  Widget build(BuildContext context) {
    final dikerjakan = statusPengerjaan != 'menunggu';
    final sedangDikerjakan = statusPengerjaan == 'sedang_dikerjakan';
    final StatusLevel level = dikerjakan
        ? StatusLevel.info
        : (siap ? StatusLevel.good : StatusLevel.warn);
    final pal = AppColors.status(level);
    final statusLabel = dikerjakan
        ? labelPengerjaan(statusPengerjaan)
        : (siap ? 'Siap dikerjakan' : 'Ditahan');

    return Pressable(
      onTap: onTap,
      child: AnimatedContainer(
        duration: AppMotion.base,
        curve: AppMotion.out,
        padding: const EdgeInsets.all(16),
        decoration: appCardDecoration(
          color: isHero ? AppColors.sageSoft : AppColors.card,
          border: isHero ? AppColors.brand : AppColors.line,
          borderWidth: isHero ? 1.4 : 1,
          shadow: AppShadows.soft,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _RankTag(rank: entry.peringkat, hero: isHero),
                      const SizedBox(height: 10),
                      Text(
                        unit.tipeKendaraan,
                        style: AppText.heading.copyWith(fontSize: 17),
                      ),
                      const SizedBox(height: 2),
                      Text(unit.noWO, style: AppText.mono),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                ScoreRing(
                  value: entry.nilaiUi,
                  color: color,
                  size: 60,
                  strokeWidth: 5,
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              rekomendasiText(
                peringkat: entry.peringkat,
                totalUnit: totalUnit,
                statusSparepart: unit.statusSparepart,
                statusSpkAsuransi: unit.statusSpkAsuransi,
                jumlahPanel: unit.jumlahPanel,
                agingHari: unit.agingHari,
                statusPengerjaan: statusPengerjaan,
              ),
              style: AppText.bodyMuted.copyWith(fontSize: 12.5),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: InfoPair(label: 'Panel', value: '${unit.jumlahPanel}'),
                ),
                Expanded(
                  child: InfoPair(
                    label: 'Aging',
                    value: '${unit.agingHari} hari',
                  ),
                ),
                Expanded(
                  flex: 2,
                  child: InfoPair(
                    label: 'Estimasi biaya',
                    value: 'Rp ${formatRupiah(unit.estimasiBiaya)}',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                StatusChip.sparepart(unit.statusSparepart, prefix: 'Part '),
                if (unit.isAsuransi)
                  StatusChip.spk(unit.statusSpkAsuransi, prefix: 'SPK '),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                PulsingDot(
                  color: pal.fill,
                  size: 7,
                  pulse: !dikerjakan && siap,
                ),
                const SizedBox(width: 2),
                Expanded(
                  child: Text(
                    statusLabel,
                    style: AppText.label.copyWith(
                      color: pal.fg,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                if (!dikerjakan)
                  AppButton(
                    label: 'Terbitkan',
                    icon: Icons.arrow_forward_rounded,
                    height: 42,
                    expand: false,
                    isLoading: isProcessing,
                    onPressed: (siap && !isProcessing)
                        ? onTerbitkanInstruksi
                        : null,
                  )
                else if (sedangDikerjakan)
                  AppButton(
                    label: 'Selesai',
                    icon: Icons.check_rounded,
                    height: 42,
                    expand: false,
                    isLoading: isProcessing,
                    onPressed: isProcessing ? null : onSelesai,
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Kartu riwayat untuk unit yang sudah ditandai selesai. Unit selesai
/// sudah keluar dari perhitungan SMART, jadi tidak ada peringkat/skor.
class FinishedUnitCard extends StatelessWidget {
  const FinishedUnitCard({super.key, required this.unit});

  final UnitWip unit;

  static const _bulan = [
    'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
    'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des',
  ];

  String _tanggal(DateTime d) => '${d.day} ${_bulan[d.month - 1]} ${d.year}';

  @override
  Widget build(BuildContext context) {
    final pal = AppColors.status(StatusLevel.good);
    final lama = unit.updatedAt.difference(unit.tanggalMasuk).inDays;
    final lamaHari = lama < 0 ? 0 : lama;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: appCardDecoration(
        color: AppColors.card,
        border: AppColors.line,
        borderWidth: 1,
        shadow: AppShadows.soft,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      unit.tipeKendaraan,
                      style: AppText.heading.copyWith(fontSize: 17),
                    ),
                    const SizedBox(height: 2),
                    Text(unit.noWO, style: AppText.mono),
                  ],
                ),
              ),
              Icon(Icons.check_circle_rounded, color: pal.fill, size: 30),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: InfoPair(label: 'Panel', value: '${unit.jumlahPanel}'),
              ),
              Expanded(
                child: InfoPair(label: 'Lama proses', value: '$lamaHari hari'),
              ),
              Expanded(
                flex: 2,
                child: InfoPair(
                  label: 'Estimasi biaya',
                  value: 'Rp ${formatRupiah(unit.estimasiBiaya)}',
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              StatusChip.sparepart(unit.statusSparepart, prefix: 'Part '),
              StatusChip.spk(unit.statusSpkAsuransi, prefix: 'SPK '),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            'Selesai · ${_tanggal(unit.updatedAt)}',
            style: AppText.label.copyWith(
              color: pal.fg,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _RankTag extends StatelessWidget {
  const _RankTag({required this.rank, required this.hero});

  final int rank;
  final bool hero;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: hero ? AppColors.brand : AppColors.sage,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        hero ? 'Prioritas utama · #$rank' : 'Peringkat $rank',
        style: AppText.caption.copyWith(
          color: hero ? Colors.white : AppColors.brandDeep,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

/// Kartu unit di dashboard Service Advisor: info unit, edit, hapus.
class SaUnitCard extends StatelessWidget {
  const SaUnitCard({
    super.key,
    required this.unit,
    required this.onEdit,
    required this.onDelete,
  });

  final UnitWip unit;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final tanggal =
        '${formatTanggal(unit.tanggalMasuk)} ${formatJam(unit.tanggalMasuk)}';

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: appCardDecoration(shadow: AppShadows.soft),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Row(
                  children: [
                    const _VehicleBadge(),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            unit.tipeKendaraan,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppText.heading.copyWith(fontSize: 17),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            unit.noWO,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppText.mono,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              _IconAction(
                icon: Icons.edit_outlined,
                color: AppColors.brand,
                onTap: onEdit,
              ),
              const SizedBox(width: 8),
              _IconAction(
                icon: Icons.delete_outline_rounded,
                color: AppColors.danger,
                onTap: onDelete,
              ),
            ],
          ),
          if (unit.namaPelanggan.isNotEmpty) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                const Icon(
                  Icons.person_outline_rounded,
                  size: 16,
                  color: AppColors.muted,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    unit.noTelepon.isEmpty
                        ? unit.namaPelanggan
                        : '${unit.namaPelanggan} · ${unit.noTelepon}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.body.copyWith(fontSize: 13.5),
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 14),
          Container(height: 1, color: AppColors.lineSoft),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: InfoPair(label: 'Masuk', value: tanggal),
              ),
              Expanded(
                child: InfoPair(
                  label: 'Aging',
                  value: '${unit.agingHari} hari',
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: InfoPair(
                  label: 'Panel',
                  value: '${unit.jumlahPanel} panel',
                ),
              ),
              Expanded(
                child: InfoPair(
                  label: 'Estimasi biaya',
                  value: 'Rp ${formatRupiah(unit.estimasiBiaya)}',
                ),
              ),
            ],
          ),
          if (unit.targetSelesai != null) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: InfoPair(
                    label: 'Target selesai',
                    value: formatTanggal(unit.targetSelesai!),
                  ),
                ),
                const Expanded(child: SizedBox.shrink()),
              ],
            ),
          ],
          const SizedBox(height: 14),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              _KategoriChip(unit: unit),
              if (unit.spkFileUrl != null)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.attach_file_rounded,
                      size: 14,
                      color: AppColors.muted,
                    ),
                    Text(
                      unit.noClaim == null || unit.noClaim!.isEmpty
                          ? 'SPK terlampir'
                          : 'SPK terlampir · ${unit.noClaim}',
                      style: AppText.caption,
                    ),
                  ],
                ),
            ],
          ),
          const SizedBox(height: 10),
          // Chip Part dan SPK selalu sebaris. FittedBox menjaga keduanya
          // tetap muat (mengecil sedikit) di layar yang sangat sempit.
          Row(
            children: [
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: StatusChip.sparepart(
                    unit.statusSparepart,
                    prefix: 'Part ',
                  ),
                ),
              ),
              // Unit cash tidak memakai SPK asuransi.
              if (unit.isAsuransi) ...[
                const SizedBox(width: 6),
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: StatusChip.spk(
                      unit.statusSpkAsuransi,
                      prefix: 'SPK ',
                    ),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

/// Penanda kategori unit: "Cash" atau "Asuransi · Bawa SPK / Tanpa SPK".
class _KategoriChip extends StatelessWidget {
  const _KategoriChip({required this.unit});

  final UnitWip unit;

  @override
  Widget build(BuildContext context) {
    final metode = unit.metodeAsuransi;
    final label = unit.isCash
        ? KategoriUnit.label(unit.kategori)
        : metode == null
        ? KategoriUnit.label(unit.kategori)
        : '${KategoriUnit.label(unit.kategori)} · ${MetodeAsuransi.label(metode)}';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: AppColors.infoBg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: AppText.caption.copyWith(
          color: AppColors.infoText,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _IconAction extends StatelessWidget {
  const _IconAction({
    required this.icon,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      scale: 0.88,
      onTap: onTap,
      child: Container(
        width: 38,
        height: 38,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Icon(icon, size: 19, color: color),
      ),
    );
  }
}

/// Kartu unit di dashboard Partman. Hanya status sparepart yang bisa
/// diketuk untuk diubah; status SPK asuransi tampil sebagai informasi.
class PartmanUnitCard extends StatelessWidget {
  const PartmanUnitCard({
    super.key,
    required this.unit,
    required this.onUbahSparepart,
  });

  final UnitWip unit;
  final VoidCallback onUbahSparepart;

  @override
  Widget build(BuildContext context) {
    return _RoleStatusCard(
      unit: unit,
      sparepartOnTap: onUbahSparepart,
      spkOnTap: null,
    );
  }
}

/// Kartu unit di dashboard Staf Asuransi. Hanya status SPK asuransi yang
/// bisa diketuk untuk diubah; status sparepart tampil sebagai informasi.
class AsuransiUnitCard extends StatelessWidget {
  const AsuransiUnitCard({
    super.key,
    required this.unit,
    required this.onUbahSpk,
    this.onTap,
  });

  final UnitWip unit;
  final VoidCallback onUbahSpk;

  /// Ketuk badan kartu untuk membuka detail unit. Ketukan pada chip SPK
  /// tetap membuka sheet ubah status.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return _RoleStatusCard(
      unit: unit,
      sparepartOnTap: null,
      spkOnTap: onUbahSpk,
      onTap: onTap,
    );
  }
}

/// Badan kartu bersama. Chip yang punya `onTap` bisa diubah, sisanya
/// hanya menampilkan status.
class _RoleStatusCard extends StatelessWidget {
  const _RoleStatusCard({
    required this.unit,
    required this.sparepartOnTap,
    required this.spkOnTap,
    this.onTap,
  });

  final UnitWip unit;
  final VoidCallback? sparepartOnTap;
  final VoidCallback? spkOnTap;

  /// Opsional. Jika null (Partman), kartu tidak bisa diketuk seperti semula.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final card = _buildCard();
    if (onTap == null) return card;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: card,
    );
  }

  Widget _buildCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: appCardDecoration(shadow: AppShadows.soft),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const _VehicleBadge(),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      unit.tipeKendaraan,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppText.heading.copyWith(fontSize: 17),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      unit.noWO,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppText.mono,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Container(height: 1, color: AppColors.lineSoft),
          const SizedBox(height: 12),
          UnitInfoSection(unit: unit),
          const SizedBox(height: 12),
          Container(height: 1, color: AppColors.lineSoft),
          const SizedBox(height: 12),
          _StatusRow(
            label: 'Sparepart',
            chip: StatusChip.sparepart(
              unit.statusSparepart,
              onTap: sparepartOnTap,
            ),
          ),
          // Unit cash tidak memakai SPK asuransi.
          if (unit.isAsuransi) ...[
            const SizedBox(height: 10),
            _StatusRow(
              label: 'SPK asuransi',
              chip: StatusChip.spk(unit.statusSpkAsuransi, onTap: spkOnTap),
            ),
          ],
        ],
      ),
    );
  }
}

class _StatusRow extends StatelessWidget {
  const _StatusRow({required this.label, required this.chip});

  final String label;
  final Widget chip;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: AppText.bodyMuted),
        chip,
      ],
    );
  }
}

/// Ringkasan data pelanggan dan pekerjaan sebuah unit. Dipakai di kartu
/// Partman / Staf Asuransi (ringkas) dan detail Kepala Bengkel ([lengkap]).
class UnitInfoSection extends StatelessWidget {
  const UnitInfoSection({super.key, required this.unit, this.lengkap = false});

  final UnitWip unit;
  final bool lengkap;

  Future<void> _bukaPdf(BuildContext context) async {
    final url = unit.spkFileUrl!;
    final ok = await bukaTautan(url);
    if (ok || !context.mounted) return;
    await Clipboard.setData(ClipboardData(text: url));
    if (!context.mounted) return;
    showAppSnackbar(
      context,
      'PDF tidak bisa dibuka. Tautan sudah disalin.',
      kind: SnackKind.error,
    );
  }

  @override
  Widget build(BuildContext context) {
    final maxLines = lengkap ? null : 2;
    final pelanggan = unit.noTelepon.isEmpty
        ? unit.namaPelanggan
        : '${unit.namaPelanggan} · ${unit.noTelepon}';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            _KategoriChip(unit: unit),
            if (unit.noClaim != null && unit.noClaim!.isNotEmpty)
              Text('No. claim ${unit.noClaim}', style: AppText.caption),
          ],
        ),
        if (unit.namaPelanggan.isNotEmpty)
          _InfoLine(
            icon: Icons.person_outline_rounded,
            label: 'Pelanggan',
            value: pelanggan,
            maxLines: 1,
          ),
        if (lengkap && unit.alamat.isNotEmpty)
          _InfoLine(
            icon: Icons.place_outlined,
            label: 'Alamat',
            value: unit.alamat,
          ),
        if (unit.keluhanPelanggan.isNotEmpty)
          _InfoLine(
            icon: Icons.chat_bubble_outline_rounded,
            label: 'Keluhan pelanggan',
            value: unit.keluhanPelanggan,
            maxLines: maxLines,
          ),
        if (unit.perintahPerbaikan.isNotEmpty)
          _InfoLine(
            icon: Icons.build_outlined,
            label: 'Perintah perbaikan',
            value: unit.perintahPerbaikan,
            maxLines: maxLines,
          ),
        if (unit.targetSelesai != null)
          _InfoLine(
            icon: Icons.event_available_rounded,
            label: 'Target selesai',
            value: formatTanggal(unit.targetSelesai!),
            maxLines: 1,
          ),
        if (unit.spkFileUrl != null) ...[
          const SizedBox(height: 12),
          AppButton(
            label: 'Buka PDF SPK',
            icon: Icons.picture_as_pdf_rounded,
            variant: AppButtonVariant.outline,
            height: 44,
            expand: false,
            onPressed: () => _bukaPdf(context),
          ),
        ],
      ],
    );
  }
}

class _InfoLine extends StatelessWidget {
  const _InfoLine({
    required this.icon,
    required this.label,
    required this.value,
    this.maxLines,
  });

  final IconData icon;
  final String label;
  final String value;
  final int? maxLines;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 1),
            child: Icon(icon, size: 16, color: AppColors.muted),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: AppText.caption),
                const SizedBox(height: 1),
                Text(
                  value,
                  maxLines: maxLines,
                  overflow: maxLines == null ? null : TextOverflow.ellipsis,
                  style: AppText.body.copyWith(fontSize: 13.5),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}