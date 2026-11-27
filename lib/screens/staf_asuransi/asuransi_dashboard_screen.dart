import 'package:flutter/material.dart';

import '../../models/unit_wip.dart';
import '../../services/unit_wip_repository.dart';
import '../../ui/ui.dart';
import 'asuransi_unit_detail_screen.dart';
import 'widgets/spk_update_sheet.dart';

enum _FilterMode { perluUpdate, semua }

class AsuransiDashboardScreen extends StatefulWidget {
  const AsuransiDashboardScreen({super.key});

  @override
  State<AsuransiDashboardScreen> createState() => _AsuransiDashboardScreenState();
}

class _AsuransiDashboardScreenState extends State<AsuransiDashboardScreen> {
  final _repo = UnitWipRepository();
  _FilterMode _filter = _FilterMode.perluUpdate;

  // Stream dibuat sekali supaya tidak berlangganan ulang saat filter diganti.
  late final Stream<List<UnitWip>> _unitStream = _repo.watchUnitWip();

  bool _perluUpdate(UnitWip u) {
    return u.statusSpkAsuransi != 'disetujui';
  }

  Future<void> _ubahSpk(UnitWip unit) async {
    final changed = await showSpkUpdateSheet(context, unit: unit, repo: _repo);
    _notifyStatusChanged(changed);
  }

  void _bukaDetail(UnitWip unit) {
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => AsuransiUnitDetailScreen(unitId: unit.id),
      ),
    );
  }

  void _notifyStatusChanged(bool? changed) {
    if (changed == true && mounted) {
      showAppSnackbar(
        context,
        'Status berhasil diperbarui. Ranking dihitung ulang.',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.canvas,
      body: StreamBuilder<List<UnitWip>>(
        stream: _unitStream,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return EmptyState(
              icon: Icons.error_outline_rounded,
              title: 'Terjadi kesalahan',
              message: '${snapshot.error}',
            );
          }
          if (!snapshot.hasData) return const PageSkeleton();

          // Staf Asuransi hanya menangani unit asuransi tanpa SPK.
          final allUnits = snapshot.data!
              .where((u) => u.perluStafAsuransi)
              .toList();
          final perluUpdateCount = allUnits.where(_perluUpdate).length;
          final filtered = _filter == _FilterMode.perluUpdate
              ? allUnits.where(_perluUpdate).toList()
              : allUnits;

          return CustomScrollView(
            slivers: [
              const SliverToBoxAdapter(child: AsuransiHeader()),
              SliverToBoxAdapter(
                child: AppContent(
                  maxWidth: 860,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
                    child: SegmentFilter<_FilterMode>(
                      current: _filter,
                      items: [
                        SegmentItem(
                          _FilterMode.perluUpdate,
                          'Perlu update',
                          count: perluUpdateCount,
                        ),
                        SegmentItem(
                          _FilterMode.semua,
                          'Semua',
                          count: allUnits.length,
                        ),
                      ],
                      onChanged: (f) => setState(() => _filter = f),
                    ),
                  ),
                ),
              ),
              if (filtered.isEmpty)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: EmptyState(
                    icon: _filter == _FilterMode.perluUpdate
                        ? Icons.task_alt_rounded
                        : Icons.inbox_outlined,
                    title: _filter == _FilterMode.perluUpdate
                        ? 'Semua SPK sudah disetujui'
                        : 'Belum ada unit',
                    message: _filter == _FilterMode.perluUpdate
                        ? 'Tidak ada SPK asuransi yang perlu diperbarui saat ini.'
                        : 'Unit asuransi tanpa SPK yang dibuat Service Advisor akan muncul di sini.',
                  ),
                )
              else
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
                  sliver: SliverList(
                    delegate: SliverChildBuilderDelegate((context, index) {
                      final unit = filtered[index];
                      return StaggeredFadeIn(
                        key: ValueKey('${_filter.name}-${unit.id}'),
                        index: index,
                        child: AppContent(
                          maxWidth: 860,
                          child: Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: AsuransiUnitCard(
                              unit: unit,
                              onUbahSpk: () => _ubahSpk(unit),
                              onTap: () => _bukaDetail(unit),
                            ),
                          ),
                        ),
                      );
                    }, childCount: filtered.length),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}
