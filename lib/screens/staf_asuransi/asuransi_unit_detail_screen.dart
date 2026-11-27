import 'package:flutter/material.dart';

import '../../models/unit_wip.dart';
import '../../services/unit_wip_repository.dart';
import '../../ui/ui.dart';
import '../../utils/wip_format.dart';
import 'widgets/spk_update_sheet.dart';

/// Detail unit untuk Staf Asuransi. Data dibaca langsung dari Firestore
/// (per dokumen) supaya status SPK yang baru diubah langsung tampil.
class AsuransiUnitDetailScreen extends StatefulWidget {
  const AsuransiUnitDetailScreen({super.key, required this.unitId});

  final String unitId;

  @override
  State<AsuransiUnitDetailScreen> createState() =>
      _AsuransiUnitDetailScreenState();
}

class _AsuransiUnitDetailScreenState extends State<AsuransiUnitDetailScreen> {
  final _repo = UnitWipRepository();

  // Dibuat sekali supaya tidak berlangganan ulang setiap rebuild.
  late final Stream<UnitWip?> _unitStream = _repo.watchUnit(widget.unitId);

  Future<void> _ubahSpk(UnitWip unit) async {
    final changed = await showSpkUpdateSheet(context, unit: unit, repo: _repo);
    if (changed == true && mounted) {
      showAppSnackbar(
        context,
        'Status berhasil diperbarui. Ranking dihitung ulang.',
      );
    }
  }

  /// Kerangka untuk kondisi tanpa data (memuat / error / unit dihapus),
  /// tetap menyediakan tombol kembali.
  Widget _plainScaffold(Widget body) {
    return Scaffold(
      backgroundColor: AppColors.canvas,
      body: Column(
        children: [
          const AppHeader(
            eyebrow: 'Staf asuransi',
            title: 'Detail unit',
            leading: HeaderBackButton(),
          ),
          Expanded(child: body),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<UnitWip?>(
      stream: _unitStream,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return _plainScaffold(
            EmptyState(
              icon: Icons.error_outline_rounded,
              title: 'Terjadi kesalahan',
              message: '${snapshot.error}',
            ),
          );
        }
        if (snapshot.connectionState == ConnectionState.waiting &&
            !snapshot.hasData) {
          return _plainScaffold(const PageSkeleton());
        }
        final unit = snapshot.data;
        if (unit == null) {
          return _plainScaffold(
            const EmptyState(
              icon: Icons.inbox_outlined,
              title: 'Unit tidak ditemukan',
              message: 'Unit ini mungkin sudah dihapus oleh Service Advisor.',
            ),
          );
        }
        return _buildDetail(unit);
      },
    );
  }

  Widget _buildDetail(UnitWip unit) {
    return Scaffold(
      backgroundColor: AppColors.canvas,
      body: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: AppHeader(
              eyebrow: 'Staf asuransi',
              title: unit.tipeKendaraan,
              extra: Text(unit.noWO, style: AppText.mono),
              leading: const HeaderBackButton(),
              bottomPadding: 30,
            ),
          ),
          SliverToBoxAdapter(
            child: AppContent(
              maxWidth: 780,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    FadeSlideIn(
                      delay: const Duration(milliseconds: 160),
                      child: _statusSpkCard(unit),
                    ),
                    const SizedBox(height: 16),
                    FadeSlideIn(
                      delay: const Duration(milliseconds: 220),
                      child: _section(
                        title: 'Data unit',
                        child: UnitInfoSection(unit: unit, lengkap: true),
                      ),
                    ),
                    const SizedBox(height: 16),
                    FadeSlideIn(
                      delay: const Duration(milliseconds: 280),
                      child: _section(
                        title: 'Rincian klaim',
                        child: Column(
                          children: [
                            _DetailRow(
                              label: 'Estimasi biaya',
                              value: 'Rp ${formatRupiah(unit.estimasiBiaya)}',
                            ),
                            _DetailRow(
                              label: 'Jumlah panel',
                              value: '${unit.jumlahPanel} panel',
                            ),
                            _DetailRow(
                              label: 'Masuk bengkel',
                              value:
                                  '${formatTanggal(unit.tanggalMasuk)} · '
                                  '${formatJam(unit.tanggalMasuk)}',
                            ),
                            _DetailRow(
                              label: 'Aging',
                              value: '${unit.agingHari} hari',
                              isLast: true,
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    FadeSlideIn(
                      delay: const Duration(milliseconds: 340),
                      child: _section(
                        title: 'Posisi unit',
                        child: Column(
                          children: [
                            _DetailRow(
                              label: 'Sparepart',
                              trailing: StatusChip.sparepart(
                                unit.statusSparepart,
                              ),
                              note: unit.statusSparepartUpdatedBy == null
                                  ? null
                                  : 'Diubah oleh ${unit.statusSparepartUpdatedBy}',
                            ),
                            _DetailRow(
                              label: 'Pengerjaan',
                              value: labelPengerjaan(unit.statusPengerjaan),
                              isLast: true,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _statusSpkCard(UnitWip unit) {
    final updatedBy = unit.statusSpkAsuransiUpdatedBy;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: appCardDecoration(shadow: AppShadows.soft),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Status SPK asuransi', style: AppText.subheading),
              StatusChip.spk(unit.statusSpkAsuransi),
            ],
          ),
          if (updatedBy != null && updatedBy.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text('Terakhir diubah oleh $updatedBy', style: AppText.caption),
          ],
          const SizedBox(height: 14),
          AppButton(
            label: 'Ubah status SPK',
            icon: Icons.edit_rounded,
            onPressed: () => _ubahSpk(unit),
          ),
        ],
      ),
    );
  }

  Widget _section({required String title, required Widget child}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: appCardDecoration(shadow: AppShadows.soft),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: AppText.subheading),
          const SizedBox(height: 10),
          child,
        ],
      ),
    );
  }
}

/// Satu baris label di kiri dan nilai (atau widget) di kanan.
class _DetailRow extends StatelessWidget {
  const _DetailRow({
    required this.label,
    this.value,
    this.trailing,
    this.note,
    this.isLast = false,
  });

  final String label;
  final String? value;
  final Widget? trailing;
  final String? note;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: isLast ? 0 : 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Text(label, style: AppText.bodyMuted),
              const SizedBox(width: 12),
              if (trailing != null)
                trailing!
              else
                Flexible(
                  child: Text(
                    value ?? '-',
                    textAlign: TextAlign.right,
                    style: AppText.body.copyWith(fontWeight: FontWeight.w600),
                  ),
                ),
            ],
          ),
          if (note != null) ...[
            const SizedBox(height: 2),
            Text(note!, style: AppText.caption),
          ],
        ],
      ),
    );
  }
}
