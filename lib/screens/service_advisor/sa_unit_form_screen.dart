import 'dart:math' as math;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../models/unit_wip.dart';
import '../../services/unit_wip_repository.dart';
import '../../ui/ui.dart';
import '../../utils/wip_format.dart';

class SaUnitFormScreen extends StatefulWidget {
  const SaUnitFormScreen({super.key, this.existingUnit});

  final UnitWip? existingUnit;

  @override
  State<SaUnitFormScreen> createState() => _SaUnitFormScreenState();
}

class _SaUnitFormScreenState extends State<SaUnitFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _repo = UnitWipRepository();

  late final TextEditingController _noWOCtrl;
  late final TextEditingController _tipeCtrl;
  late final TextEditingController _panelCtrl;
  late final TextEditingController _biayaCtrl;
  late final TextEditingController _namaCtrl;
  late final TextEditingController _teleponCtrl;
  late final TextEditingController _alamatCtrl;
  late final TextEditingController _keluhanCtrl;
  late final TextEditingController _perintahCtrl;

  /// Tanggal + jam masuk dalam satu nilai.
  late DateTime _tanggalMasuk;
  DateTime? _targetSelesai;
  late String _kategori;
  late String _metodeAsuransi;

  bool _isSaving = false;

  bool get _isEditMode => widget.existingUnit != null;
  bool get _isAsuransi => _kategori == KategoriUnit.asuransi;

  @override
  void initState() {
    super.initState();
    final u = widget.existingUnit;
    _noWOCtrl = TextEditingController(text: u?.noWO ?? '');
    _tipeCtrl = TextEditingController(text: u?.tipeKendaraan ?? '');
    _panelCtrl = TextEditingController(text: u?.jumlahPanel.toString() ?? '');
    _biayaCtrl = TextEditingController(
      text: u?.estimasiBiaya.toStringAsFixed(0) ?? '',
    );
    _namaCtrl = TextEditingController(text: u?.namaPelanggan ?? '');
    _teleponCtrl = TextEditingController(text: u?.noTelepon ?? '');
    _alamatCtrl = TextEditingController(text: u?.alamat ?? '');
    _keluhanCtrl = TextEditingController(text: u?.keluhanPelanggan ?? '');
    _perintahCtrl = TextEditingController(text: u?.perintahPerbaikan ?? '');

    final now = DateTime.now();
    _tanggalMasuk =
        u?.tanggalMasuk ??
        DateTime(now.year, now.month, now.day, now.hour, now.minute);
    _targetSelesai = u?.targetSelesai;
    _kategori = u?.kategori ?? KategoriUnit.cash;
    // Default konservatif: tanpa SPK -> status awal "Proses Klaim".
    _metodeAsuransi = u?.metodeAsuransi ?? MetodeAsuransi.tanpaSpk;
  }

  @override
  void dispose() {
    _noWOCtrl.dispose();
    _tipeCtrl.dispose();
    _panelCtrl.dispose();
    _biayaCtrl.dispose();
    _namaCtrl.dispose();
    _teleponCtrl.dispose();
    _alamatCtrl.dispose();
    _keluhanCtrl.dispose();
    _perintahCtrl.dispose();
    super.dispose();
  }

  Widget _pickerTheme(BuildContext context, Widget? child) {
    return Theme(
      data: Theme.of(context).copyWith(
        colorScheme: const ColorScheme.light(
          primary: AppColors.brand,
          onPrimary: AppColors.card,
          surface: AppColors.card,
          onSurface: AppColors.ink,
        ),
      ),
      child: child!,
    );
  }

  Future<void> _pickTanggal() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _tanggalMasuk,
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
      builder: _pickerTheme,
    );
    if (picked == null) return;

    var next = DateTime(
      picked.year,
      picked.month,
      picked.day,
      _tanggalMasuk.hour,
      _tanggalMasuk.minute,
    );
    // Jam yang sudah dipilih tidak boleh melewati waktu sekarang.
    final now = DateTime.now();
    if (next.isAfter(now)) {
      next = DateTime(now.year, now.month, now.day, now.hour, now.minute);
    }
    setState(() => _tanggalMasuk = next);
  }

  Future<void> _pickJam() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_tanggalMasuk),
      builder: _pickerTheme,
    );
    if (picked == null) return;

    final next = DateTime(
      _tanggalMasuk.year,
      _tanggalMasuk.month,
      _tanggalMasuk.day,
      picked.hour,
      picked.minute,
    );
    if (next.isAfter(DateTime.now())) {
      if (mounted) {
        showAppSnackbar(
          context,
          'Jam masuk tidak boleh melewati waktu sekarang.',
          kind: SnackKind.error,
        );
      }
      return;
    }
    setState(() => _tanggalMasuk = next);
  }

  Future<void> _pickTarget() async {
    final first = DateTime(
      _tanggalMasuk.year,
      _tanggalMasuk.month,
      _tanggalMasuk.day,
    );
    final today = DateTime.now();
    final todayDate = DateTime(today.year, today.month, today.day);
    var initial = _targetSelesai ?? (todayDate.isAfter(first) ? todayDate : first);
    if (initial.isBefore(first)) initial = first;

    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: first,
      lastDate: DateTime(today.year + 2, 12, 31),
      builder: _pickerTheme,
    );
    if (picked != null) setState(() => _targetSelesai = picked);
  }

  String _bersihkanTelepon(String raw) =>
      raw.replaceAll(RegExp(r'[\s\-()]'), '');

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    final target = _targetSelesai;
    if (target != null) {
      final tglMasuk = DateTime(
        _tanggalMasuk.year,
        _tanggalMasuk.month,
        _tanggalMasuk.day,
      );
      if (target.isBefore(tglMasuk)) {
        showAppSnackbar(
          context,
          'Target selesai tidak boleh sebelum tanggal masuk.',
          kind: SnackKind.error,
        );
        return;
      }
    }

    setState(() => _isSaving = true);
    try {
      final jumlahPanel = int.parse(_panelCtrl.text);
      final estimasiBiaya = double.parse(_biayaCtrl.text);

      final noWO = _noWOCtrl.text.trim();
      final sudahDipakai = await _repo.isNoWOTaken(
        noWO,
        exceptUnitId: widget.existingUnit?.id,
      );
      if (sudahDipakai) {
        if (mounted) {
          showAppSnackbar(
            context,
            'No. WO $noWO sudah dipakai unit lain.',
            kind: SnackKind.error,
          );
        }
        return;
      }

      final metode = _isAsuransi ? _metodeAsuransi : null;
      final telepon = _bersihkanTelepon(_teleponCtrl.text);

      if (_isEditMode) {
        // Status sparepart & SPK sengaja tidak disentuh di mode edit:
        // keduanya milik Partman dan Staf Asuransi.
        await _repo.updateUnitFields(widget.existingUnit!.id, {
          'noWO': noWO,
          'tipeKendaraan': _tipeCtrl.text.trim(),
          'tanggalMasuk': Timestamp.fromDate(_tanggalMasuk),
          'kategori': _kategori,
          'metodeAsuransi': metode ?? FieldValue.delete(),
          'namaPelanggan': _namaCtrl.text.trim(),
          'noTelepon': telepon,
          'alamat': _alamatCtrl.text.trim(),
          'keluhanPelanggan': _keluhanCtrl.text.trim(),
          'perintahPerbaikan': _perintahCtrl.text.trim(),
          'targetSelesai': target != null
              ? Timestamp.fromDate(target)
              : FieldValue.delete(),
          'jumlahPanel': jumlahPanel,
          'estimasiBiaya': estimasiBiaya,
        });
      } else {
        final uid = FirebaseAuth.instance.currentUser!.uid;
        final newUnit = UnitWip(
          id: '',
          noWO: noWO,
          tipeKendaraan: _tipeCtrl.text.trim(),
          tanggalMasuk: _tanggalMasuk,
          kategori: _kategori,
          metodeAsuransi: metode,
          namaPelanggan: _namaCtrl.text.trim(),
          noTelepon: telepon,
          alamat: _alamatCtrl.text.trim(),
          keluhanPelanggan: _keluhanCtrl.text.trim(),
          perintahPerbaikan: _perintahCtrl.text.trim(),
          targetSelesai: target,
          jumlahPanel: jumlahPanel,
          statusSparepart: 'back_order',
          statusSpkAsuransi: UnitWip.statusSpkAwal(_kategori, metode),
          estimasiBiaya: estimasiBiaya,
          statusPengerjaan: 'menunggu',
          createdBy: uid,
          updatedAt: DateTime.now(),
        );
        await _repo.createUnit(newUnit);
      }

      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        showAppSnackbar(context, 'Gagal menyimpan: $e', kind: SnackKind.error);
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  // ---------------------------------------------------------------- widgets

  String? _wajib(String? v) =>
      (v == null || v.trim().isEmpty) ? 'Wajib diisi' : null;

  Widget _sectionTitle(String text) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 10, top: 6),
      child: Text(
        text.toUpperCase(),
        style: AppText.label.copyWith(
          fontWeight: FontWeight.w600,
          letterSpacing: 0.6,
        ),
      ),
    );
  }

  Widget _segmentField({required String label, required Widget control}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 6),
          child: Text(
            label,
            style: AppText.caption.copyWith(fontWeight: FontWeight.w600),
          ),
        ),
        control,
      ],
    );
  }

  Widget _kategoriSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _segmentField(
          label: 'Kategori pembayaran',
          control: SegmentFilter<String>(
            current: _kategori,
            items: const [
              SegmentItem(KategoriUnit.cash, 'Cash'),
              SegmentItem(KategoriUnit.asuransi, 'Asuransi'),
            ],
            onChanged: (v) => setState(() => _kategori = v),
          ),
        ),
        AnimatedSize(
          duration: AppMotion.base,
          curve: AppMotion.out,
          alignment: Alignment.topCenter,
          child: _isAsuransi
              ? Padding(
                  padding: const EdgeInsets.only(top: 14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _segmentField(
                        label: 'Surat perintah kerja (SPK) asuransi',
                        control: SegmentFilter<String>(
                          current: _metodeAsuransi,
                          items: const [
                            SegmentItem(MetodeAsuransi.denganSpk, 'Bawa SPK'),
                            SegmentItem(MetodeAsuransi.tanpaSpk, 'Tanpa SPK'),
                          ],
                          onChanged: (v) => setState(() => _metodeAsuransi = v),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Padding(
                        padding: const EdgeInsets.only(left: 4),
                        child: Text(
                          _metodeAsuransi == MetodeAsuransi.denganSpk
                              ? 'Pelanggan membawa SPK dari asuransi. Status SPK awal: Disetujui.'
                              : 'Pelanggan belum membawa SPK. Status SPK awal: Proses Klaim, '
                                    'ditangani Staf Asuransi.',
                          style: AppText.caption,
                        ),
                      ),
                    ],
                  ),
                )
              : const SizedBox(width: double.infinity),
        ),
      ],
    );
  }

  Widget _textField({
    required String label,
    required String hint,
    required TextEditingController controller,
    String? Function(String?)? validator,
    TextInputType? keyboardType,
    List<TextInputFormatter>? inputFormatters,
    int maxLines = 1,
    int? minLines,
    TextCapitalization capitalization = TextCapitalization.none,
  }) {
    return FieldBox(
      label: label,
      child: TextFormField(
        controller: controller,
        keyboardType: keyboardType,
        inputFormatters: inputFormatters,
        minLines: minLines,
        maxLines: maxLines,
        textCapitalization: capitalization,
        decoration: plainInputDecoration(hint),
        validator: validator,
      ),
    );
  }

  Widget _tanggalJamFields() {
    final tanggal = FieldBox(
      label: 'Tanggal masuk',
      child: InkWell(
        onTap: _pickTanggal,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              formatTanggal(_tanggalMasuk),
              style: AppText.body.copyWith(fontSize: 14.5),
            ),
            const Icon(
              Icons.calendar_today_rounded,
              size: 18,
              color: AppColors.muted,
            ),
          ],
        ),
      ),
    );
    final jam = FieldBox(
      label: 'Jam masuk',
      child: InkWell(
        onTap: _pickJam,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              formatJam(_tanggalMasuk),
              style: AppText.body.copyWith(fontSize: 14.5),
            ),
            const Icon(
              Icons.access_time_rounded,
              size: 18,
              color: AppColors.muted,
            ),
          ],
        ),
      ),
    );
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(flex: 3, child: tanggal),
        const SizedBox(width: 14),
        Expanded(flex: 2, child: jam),
      ],
    );
  }

  Widget _targetSelesaiField() {
    final target = _targetSelesai;
    return FieldBox(
      label: 'Target selesai (opsional)',
      child: InkWell(
        onTap: _pickTarget,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              target == null ? 'Belum ditentukan' : formatTanggal(target),
              style: AppText.body.copyWith(
                fontSize: 14.5,
                color: target == null ? AppColors.hint : null,
              ),
            ),
            if (target == null)
              const Icon(
                Icons.event_available_rounded,
                size: 18,
                color: AppColors.muted,
              )
            else
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => setState(() => _targetSelesai = null),
                child: const Padding(
                  padding: EdgeInsets.all(2),
                  child: Icon(
                    Icons.close_rounded,
                    size: 18,
                    color: AppColors.muted,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _panelAndCostFields() {
    final panelField = FieldBox(
      label: 'Jumlah panel',
      child: TextFormField(
        controller: _panelCtrl,
        keyboardType: TextInputType.number,
        decoration: plainInputDecoration('Isi dalam jumlah panel'),
        validator: (value) {
          final number = int.tryParse(value ?? '');
          if (number == null || number <= 0) return 'Harus angka bulat > 0';
          return null;
        },
      ),
    );
    final costField = FieldBox(
      label: 'Estimasi biaya (Rp)',
      child: TextFormField(
        controller: _biayaCtrl,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        decoration: plainInputDecoration('Isi dalam rupiah penuh'),
        validator: (value) {
          final number = double.tryParse(value ?? '');
          if (number == null || number <= 0) return 'Harus angka > 0';
          return null;
        },
      ),
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth >= 560) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: panelField),
              const SizedBox(width: 14),
              Expanded(child: costField),
            ],
          );
        }
        return Column(
          children: [panelField, const SizedBox(height: 14), costField],
        );
      },
    );
  }

  String _statusAwalCaption() {
    final base =
        'Status sparepart diisi oleh Partman dan status SPK asuransi oleh Staf Asuransi.';
    if (_isEditMode) return '$base Status yang sudah ada tidak diubah dari form ini.';
    if (!_isAsuransi) {
      return '$base Unit cash tidak memerlukan SPK asuransi. Nilai awal sparepart: Back Order.';
    }
    final spk = labelSpk(UnitWip.statusSpkAwal(_kategori, _metodeAsuransi));
    return '$base Nilai awal unit baru: Back Order dan $spk.';
  }

  @override
  Widget build(BuildContext context) {
    // Setiap bagian muncul bergantian dengan jeda yang makin panjang.
    var step = 0;
    Widget item(Widget child, {double gap = 14}) {
      final delay = Duration(milliseconds: 60 + math.min(step++ * 45, 500));
      return Padding(
        padding: EdgeInsets.only(bottom: gap),
        child: FadeSlideIn(delay: delay, child: child),
      );
    }

    return Scaffold(
      backgroundColor: AppColors.canvas,
      body: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(child: FormHeader(isEditMode: _isEditMode)),
          SliverToBoxAdapter(
            child: AppContent(
              maxWidth: 760,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      item(
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: AppColors.sageSoft,
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(color: AppColors.line),
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 38,
                                height: 38,
                                decoration: BoxDecoration(
                                  color: AppColors.card.withValues(alpha: 0.8),
                                  borderRadius: BorderRadius.circular(13),
                                ),
                                child: const Icon(
                                  Icons.directions_car_filled_rounded,
                                  color: AppColors.brandDeep,
                                  size: 19,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      _isEditMode
                                          ? 'Perbarui data unit'
                                          : 'Catat unit baru',
                                      style: AppText.subheading,
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      'Isi data pelanggan, kendaraan, dan estimasi pekerjaan.',
                                      style: AppText.caption,
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        gap: 20,
                      ),

                      // --- Kategori
                      item(_kategoriSection(), gap: 22),

                      // --- Pelanggan
                      item(_sectionTitle('Data pelanggan'), gap: 0),
                      item(
                        _textField(
                          label: 'Nama pelanggan',
                          hint: 'Nama lengkap pelanggan',
                          controller: _namaCtrl,
                          capitalization: TextCapitalization.words,
                          validator: _wajib,
                        ),
                      ),
                      item(
                        _textField(
                          label: 'No. telepon',
                          hint: 'Contoh: 081234567890',
                          controller: _teleponCtrl,
                          keyboardType: TextInputType.phone,
                          inputFormatters: [
                            FilteringTextInputFormatter.allow(
                              RegExp(r'[0-9+\-\s()]'),
                            ),
                          ],
                          validator: (v) {
                            final cleaned = _bersihkanTelepon(v ?? '');
                            if (cleaned.isEmpty) return 'Wajib diisi';
                            if (!RegExp(r'^\+?\d{9,15}$').hasMatch(cleaned)) {
                              return 'Nomor telepon tidak valid (9-15 digit)';
                            }
                            return null;
                          },
                        ),
                      ),
                      item(
                        _textField(
                          label: 'Alamat',
                          hint: 'Alamat pelanggan',
                          controller: _alamatCtrl,
                          keyboardType: TextInputType.streetAddress,
                          capitalization: TextCapitalization.sentences,
                          minLines: 2,
                          maxLines: 4,
                          validator: _wajib,
                        ),
                        gap: 22,
                      ),

                      // --- Kendaraan
                      item(_sectionTitle('Data kendaraan'), gap: 0),
                      item(
                        _textField(
                          label: 'No. WO / PKB',
                          hint: 'Contoh: 150021-BPM-2026-11-000001',
                          controller: _noWOCtrl,
                          validator: _wajib,
                        ),
                      ),
                      item(
                        _textField(
                          label: 'Tipe kendaraan',
                          hint: 'Contoh: Mitsubishi Xpander',
                          controller: _tipeCtrl,
                          validator: _wajib,
                        ),
                      ),
                      item(_tanggalJamFields(), gap: 22),

                      // --- Pekerjaan
                      item(_sectionTitle('Pekerjaan'), gap: 0),
                      item(
                        _textField(
                          label: 'Keluhan pelanggan',
                          hint: 'Apa yang dikeluhkan pelanggan',
                          controller: _keluhanCtrl,
                          capitalization: TextCapitalization.sentences,
                          keyboardType: TextInputType.multiline,
                          minLines: 2,
                          maxLines: 5,
                          validator: _wajib,
                        ),
                      ),
                      item(
                        _textField(
                          label: 'Perintah perbaikan',
                          hint: 'Pekerjaan yang harus dilakukan',
                          controller: _perintahCtrl,
                          capitalization: TextCapitalization.sentences,
                          keyboardType: TextInputType.multiline,
                          minLines: 2,
                          maxLines: 5,
                          validator: _wajib,
                        ),
                      ),
                      item(_panelAndCostFields()),
                      item(_targetSelesaiField(), gap: 10),

                      Text(_statusAwalCaption(), style: AppText.caption),
                      const SizedBox(height: 28),
                      CancelSaveButtons(
                        isSaving: _isSaving,
                        onCancel: () => Navigator.pop(context),
                        onSave: _submit,
                        saveFlex: 2,
                      ),
                    ],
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