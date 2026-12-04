import 'dart:async';

import 'package:flutter/material.dart';

import '../../../app/app_scope.dart';
import '../../../app/import_session.dart';
import '../../../data/import/csv_reader.dart';
import '../../../data/sample_import_source.dart';
import '../../../domain/import/date_text.dart';
import '../../../domain/import/month_calendar.dart';
import '../../../domain/import/presets.dart';
import '../../../domain/import/roster_import.dart';
import '../../../domain/import/sheet.dart';
import '../../../domain/import/table_import.dart';
import '../../../domain/import_models.dart';
import '../../../domain/models.dart';
import '../../components/dialogs.dart';
import '../../components/layout.dart';
import '../../format/id_format.dart';
import '../../theme/tokens.dart';
import 'image_adjust_screen.dart';
import 'import_review_screen.dart';

/// UI-08 bagian pertama: bagian file (sheet/encoding), cara membaca
/// (tabel/roster), pemetaan kolom atau kode shift, dan keputusan wajib
/// (urutan tanggal, tahun) sebelum pratinjau (PRD §13).
class ImportSetupScreen extends StatefulWidget {
  const ImportSetupScreen({required this.session, super.key});

  final ImportSession session;

  @override
  State<ImportSetupScreen> createState() => _ImportSetupScreenState();
}

class _ImportSetupScreenState extends State<ImportSetupScreen> {
  late final TextEditingController _name = TextEditingController(
    text: widget.session.batchName,
  );
  bool _loading = false;

  ImportSession get s => widget.session;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<bool> _confirmLeave() => confirmAction(
    context,
    title: 'Batalkan impor?',
    message: 'Belum ada yang disimpan. Tidak ada kegiatan yang dibuat.',
    confirmLabel: 'Batalkan impor',
    cancelLabel: 'Lanjut memeriksa',
    destructive: true,
  );

  Future<void> _next() async {
    s.batchName = _name.text;
    setState(() => _loading = true);
    await s.refreshCandidates();
    if (!mounted) return;
    setState(() => _loading = false);
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        settings: const RouteSettings(name: '/import/review'),
        builder: (_) => ImportReviewScreen(session: s),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final navigator = Navigator.of(context);
        if (await _confirmLeave()) navigator.pop();
      },
      child: Scaffold(
        appBar: ScreenHeader(title: 'Periksa file', subtitle: s.fileName),
        body: ListenableBuilder(
          listenable: s,
          builder: (context, _) {
            final pending = s.pendingDecisions;
            return ListView(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.screen,
                0,
                AppSpacing.screen,
                AppSpacing.xxxl,
              ),
              children: [
                const ImportStepper(current: 1),
                const SizedBox(height: AppSpacing.lg),
                ..._batchSection(context),
                if (s.format == ImportFormat.ics)
                  ..._icsSection(context)
                else
                  ..._tableSection(context),
                ..._decisionSection(context),
                const SizedBox(height: AppSpacing.lg),
                if (pending.isNotEmpty)
                  NoticeBanner(
                    key: const Key('import-pending'),
                    icon: Icons.rule,
                    background: AppColors.warningSoft,
                    foreground: AppColors.warning,
                    message: 'Sebelum pratinjau:\n• ${pending.join('\n• ')}',
                  ),
                const SizedBox(height: AppSpacing.md),
                FilledButton.icon(
                  key: const Key('import-next'),
                  onPressed: pending.isEmpty && !_loading ? _next : null,
                  icon: _loading
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.fact_check_outlined),
                  label: const Text('Lanjut ke pratinjau'),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  // ---------------------------------------------------------------- kelompok

  List<Widget> _batchSection(BuildContext context) {
    final target = s.updateTarget;
    if (target != null) {
      return [
        NoticeBanner(
          icon: Icons.sync_alt,
          background: AppColors.primarySoft,
          foreground: AppColors.primaryDeep,
          message:
              'Memperbarui kelompok "${target.name}". Pratinjau akan '
              'menunjukkan yang baru, berubah, dan hilang dari file.',
        ),
        const SectionTitle('Cara memperbarui'),
        RadioGroup<BatchUpdateMode>(
          groupValue: s.updateMode,
          onChanged: (v) => setState(() => s.updateMode = v!),
          child: Column(
            children: [
              for (final m in BatchUpdateMode.values)
                RadioListTile<BatchUpdateMode>(
                  key: Key('import-update-${m.name}'),
                  value: m,
                  title: Text(m.label),
                  subtitle: Text(
                    m == BatchUpdateMode.addOnly
                        ? 'Kegiatan lama tidak disentuh.'
                        : 'Yang berubah atau hilang di file diganti/dibatalkan. '
                              'Riwayat selesai tetap.',
                  ),
                ),
            ],
          ),
        ),
      ];
    }
    return [
      TextField(
        key: const Key('import-batch-name'),
        controller: _name,
        decoration: const InputDecoration(
          labelText: 'Nama kelompok impor',
          helperText: 'Untuk membuka atau membatalkan semuanya nanti.',
        ),
        onChanged: (v) => s.batchName = v,
      ),
    ];
  }

  // --------------------------------------------------------------------- ICS

  List<Widget> _icsSection(BuildContext context) {
    final events = s.icsEvents;
    final recurring = events.where((e) => e.rrule != null).length;
    return [
      const SectionTitle('Isi kalender'),
      SectionCard(
        children: [
          DetailRow(
            icon: Icons.event_note_outlined,
            label: 'Kejadian di file',
            value: '${events.length} ($recurring berulang)',
          ),
          DetailRow(
            key: const Key('import-ics-start'),
            icon: Icons.date_range_outlined,
            label: 'Impor mulai',
            value: IdFormat.date(s.icsRangeStart),
            onTap: () async {
              final picked = await showDatePicker(
                context: context,
                initialDate: s.icsRangeStart,
                firstDate: DateTime(s.icsRangeStart.year - 2),
                lastDate: DateTime(s.icsRangeStart.year + 3),
              );
              if (picked != null) s.setIcsOptions(rangeStart: picked);
            },
          ),
        ],
      ),
      const SizedBox(height: AppSpacing.sm),
      Text(
        'Kegiatan diambil untuk 1 tahun sejak tanggal mulai. Pola berulang '
        'yang tidak bisa diedit di aplikasi diuraikan menjadi jadwal tetap.',
        style: Theme.of(context).textTheme.bodySmall
            ?.copyWith(color: AppColors.textMuted),
      ),
      const SectionTitle('Untuk semua kegiatan'),
      _categoryDropdown(
        key: const Key('import-ics-category'),
        value: s.icsCategory,
        onChanged: (c) => s.setIcsOptions(category: c),
      ),
      const SizedBox(height: AppSpacing.md),
      _reminderDropdown(
        value: s.icsReminder,
        onChanged: (r) => s.setIcsOptions(reminder: r),
      ),
    ];
  }

  // ------------------------------------------------------------------- tabel

  List<Widget> _tableSection(BuildContext context) {
    final sheet = s.sheet;
    if (sheet == null) return const [];
    return [
      const SectionTitle('Bagian file'),
      if (s.sheets.length > 1) ...[
        DropdownButtonFormField<int>(
          key: const Key('import-sheet'),
          isExpanded: true,
          initialValue: s.sheetIndex,
          decoration: InputDecoration(labelText: s.isPdf ? 'Halaman' : 'Sheet'),
          items: [
            for (var i = 0; i < s.sheets.length; i++)
              DropdownMenuItem(
                value: i,
                child: Text(
                  '${s.sheets[i].name}'
                  '${s.sheets[i].isEmpty ? ' (kosong)' : ''}',
                ),
              ),
          ],
          onChanged: (i) => s.selectSheet(i!),
        ),
        const SizedBox(height: AppSpacing.md),
      ],
      if (s.isPdf || s.isImage) ...[
        OutlinedButton.icon(
          key: const Key('import-source'),
          onPressed: () => SourceImageScreen.open(
            context,
            load: s.sourcePng,
            title: '${s.fileName} · ${sheet.name}',
          ),
          icon: const Icon(Icons.image_search_outlined),
          label: const Text('Lihat sumber'),
        ),
        const SizedBox(height: AppSpacing.md),
      ],
      if (s.sheetNeedsOcr) ...[
        const NoticeBanner(
          icon: Icons.document_scanner_outlined,
          background: AppColors.warningSoft,
          foreground: AppColors.warning,
          message:
              'Halaman ini hasil scan (tanpa lapisan teks). Baca dengan OCR '
              'di HP; hasilnya wajib diperiksa baris per baris.',
        ),
        const SizedBox(height: AppSpacing.sm),
        FilledButton.icon(
          key: const Key('import-ocr'),
          onPressed: s.ocrRunning
              ? null
              : () async {
                  try {
                    await s.ocrCurrentSheet();
                  } on Object catch (e) {
                    if (context.mounted) {
                      showStatus(context, 'OCR gagal: $e');
                    }
                  }
                },
          icon: s.ocrRunning
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.document_scanner_outlined),
          label: Text(s.ocrRunning ? 'Membaca…' : 'Baca teks (OCR)'),
        ),
        const SizedBox(height: AppSpacing.md),
      ],
      if (s.ocrSheets.contains(s.sheetIndex)) ...[
        const NoticeBanner(
          icon: Icons.fact_check_outlined,
          background: AppColors.warningSoft,
          foreground: AppColors.warning,
          message:
              'Dibaca dengan OCR: susunan tabel dan huruf bisa keliru. Di '
              'pratinjau, setiap baris harus Anda cocokkan dengan sumber '
              'lalu centang sendiri.',
        ),
        const SizedBox(height: AppSpacing.md),
      ],
      if (s.format == ImportFormat.csv) ...[
        DropdownButtonFormField<CsvDelimiter>(
          key: const Key('import-delimiter'),
          isExpanded: true,
          initialValue: s.delimiter,
          decoration: const InputDecoration(labelText: 'Pemisah kolom'),
          items: [
            for (final d in CsvDelimiter.values.skip(1))
              DropdownMenuItem(value: d, child: Text(d.label)),
          ],
          onChanged: (d) => unawaited(s.setCsvOptions(delimiter: d)),
        ),
        const SizedBox(height: AppSpacing.md),
        DropdownButtonFormField<TextEncodingChoice>(
          key: const Key('import-encoding'),
          isExpanded: true,
          initialValue: s.encoding,
          decoration: const InputDecoration(labelText: 'Encoding teks'),
          items: [
            for (final e in TextEncodingChoice.values.skip(1))
              DropdownMenuItem(value: e, child: Text(e.label)),
          ],
          onChanged: (e) => unawaited(s.setCsvOptions(encoding: e)),
        ),
        const SizedBox(height: AppSpacing.md),
      ],
      SegmentedButton<TableMode>(
        segments: [
          const ButtonSegment(
            value: TableMode.table,
            icon: Icon(Icons.table_rows_outlined),
            label: Text('Tabel', key: Key('import-mode-table')),
          ),
          const ButtonSegment(
            value: TableMode.roster,
            icon: Icon(Icons.view_week_outlined),
            label: Text('Roster', key: Key('import-mode-roster')),
          ),
          if (s.hasCalendar)
            const ButtonSegment(
              value: TableMode.calendar,
              icon: Icon(Icons.calendar_month_outlined),
              label: Text('Kalender', key: Key('import-mode-calendar')),
            ),
        ],
        selected: {s.mode},
        onSelectionChanged: (v) => s.setMode(v.first),
      ),
      const SizedBox(height: AppSpacing.xs),
      Text(
        s.mode.label,
        style: Theme.of(context).textTheme.bodySmall
            ?.copyWith(color: AppColors.textMuted),
      ),
      if (s.mode == TableMode.calendar)
        ..._calendarSection(context)
      else ...[
        const SectionTitle('Pratinjau isi'),
        if (sheet.rowCount == 0)
          // Halaman scan sebelum OCR: belum ada yang bisa dipetakan.
          Text(
            s.sheetNeedsOcr
                ? 'Belum ada teks. Ketuk "Baca teks (OCR)" di atas.'
                : 'Bagian ini kosong. Pilih bagian lain.',
            key: const Key('import-empty-sheet'),
            style: Theme.of(context).textTheme.bodyMedium
                ?.copyWith(color: AppColors.textMuted),
          )
        else ...[
          _SheetPreview(
            sheet: sheet,
            headerRow: s.mode == TableMode.table
                ? s.tableMapping.headerRow
                : s.rosterMapping.dateRow,
          ),
          if (s.mode == TableMode.table)
            ..._tableMapping(context, sheet)
          else
            ..._rosterMapping(context, sheet),
        ],
      ],
    ];
  }

  // -------------------------------------------------------------- kalender

  List<Widget> _calendarSection(BuildContext context) {
    final pages = s.calendarPages;
    final m = s.calendarMapping;
    final muted = Theme.of(context).textTheme.bodySmall
        ?.copyWith(color: AppColors.textMuted);
    if (pages.isEmpty) {
      return [
        const SizedBox(height: AppSpacing.md),
        Text(
          'Bagian ini bukan kalender bulanan. Pilih halaman lain.',
          style: muted,
        ),
      ];
    }
    String monthLabel(MonthCalendarPage p) =>
        '${IdFormat.monthNames[p.month - 1]} ${p.year}';
    final entries = [for (final p in pages) ...p.entries];
    final fromList = entries.where((e) => e.fromList).length;
    final upcoming = [
      for (final e in entries)
        if (!e.dates.last.isBefore(m.from)) e,
    ];
    return [
      const SectionTitle('Isi kalender'),
      SectionCard(
        children: [
          DetailRow(
            icon: Icons.calendar_month_outlined,
            label: 'Bulan',
            value: pages.length == 1
                ? monthLabel(pages.single)
                : '${monthLabel(pages.first)} – ${monthLabel(pages.last)} '
                      '(${pages.length} halaman)',
          ),
          DetailRow(
            key: const Key('import-cal-count'),
            icon: Icons.event_note_outlined,
            label: 'Kegiatan terbaca',
            value:
                '${entries.length - fromList} di kotak · '
                '$fromList di daftar samping',
          ),
          if (s.holidayCount > 0)
            DetailRow(
              icon: Icons.beach_access_outlined,
              label: 'Kotak merah (libur)',
              value: '${s.holidayCount} tanggal',
            ),
          DetailRow(
            key: const Key('import-cal-start'),
            icon: Icons.date_range_outlined,
            label: 'Impor mulai',
            value: IdFormat.date(m.from),
            onTap: () async {
              final picked = await showDatePicker(
                context: context,
                initialDate: m.from,
                firstDate: DateTime(m.from.year - 3),
                lastDate: DateTime(m.from.year + 3),
              );
              if (picked != null) {
                s.setCalendarMapping(m.copyWith(from: picked));
              }
            },
          ),
        ],
      ),
      if (pages.any((p) => p.yearGuessed)) ...[
        const SizedBox(height: AppSpacing.sm),
        Text(
          'Tahun tidak tertulis di sebagian halaman; dianggap tahun '
          'halaman sebelumnya atau tahun ini.',
          style: muted,
        ),
      ],
      const SizedBox(height: AppSpacing.md),
      const NoticeBanner(
        icon: Icons.grid_view_outlined,
        background: AppColors.primarySoft,
        foreground: AppColors.primaryDeep,
        message:
            'Susunan kalender ditebak dari posisi tulisan. Kegiatan yang '
            'melebar beberapa kotak dibuat per hari. Cocokkan dengan '
            '"Lihat sumber"; kegiatan dari daftar di samping kalender tidak '
            'dicentang otomatis.',
      ),
      const SectionTitle('Contoh hasil baca'),
      if (upcoming.isEmpty)
        Text('Tidak ada kegiatan sejak tanggal mulai.', style: muted)
      else
        SectionCard(
          children: [
            for (final e in upcoming.take(6))
              DetailRow(
                icon: e.fromList
                    ? Icons.format_list_bulleted
                    : Icons.event_outlined,
                label: e.dates.length == 1
                    ? calendarDateLabel(e.dates.first)
                    : '${calendarDateLabel(e.dates.first)}–'
                          '${calendarDateLabel(e.dates.last)}',
                value: e.title,
              ),
          ],
        ),
      const SectionTitle('Untuk semua kegiatan'),
      _categoryDropdown(
        key: const Key('import-cal-category'),
        value: m.category,
        onChanged: (c) => s.setCalendarMapping(m.copyWith(category: c)),
      ),
      const SizedBox(height: AppSpacing.md),
      DropdownButtonFormField<int?>(
        key: const Key('import-cal-time'),
        isExpanded: true,
        initialValue: m.startMinutes,
        decoration: const InputDecoration(labelText: 'Waktu kegiatan'),
        items: [
          const DropdownMenuItem<int?>(
            child: Text('Tanpa jam (tanpa pengingat)'),
          ),
          for (final h in const [5, 6, 7, 8, 12, 13, 16, 19])
            DropdownMenuItem<int?>(
              value: h * 60,
              child: Text('Mulai pukul ${h.toString().padLeft(2, '0')}.00'),
            ),
        ],
        onChanged: (v) =>
            s.setCalendarMapping(m.copyWith(startMinutes: () => v)),
      ),
      if (m.startMinutes != null) ...[
        const SizedBox(height: AppSpacing.md),
        _reminderDropdown(
          value: m.reminder,
          onChanged: (r) => s.setCalendarMapping(m.copyWith(reminder: r)),
        ),
      ],
      const SizedBox(height: AppSpacing.sm),
      Text(
        'Kegiatan yang jamnya tertulis di kotak (mis. 08.00-10.00) memakai '
        'jam itu dengan pengingat yang dipilih.',
        style: muted,
      ),
    ];
  }

  Widget _rowDropdown({
    required Key key,
    required String label,
    required int value,
    required SourceSheet sheet,
    required ValueChanged<int> onChanged,
  }) {
    final max = sheet.rowCount < 30 ? sheet.rowCount : 30;
    return DropdownButtonFormField<int>(
      key: key,
      isExpanded: true,
      initialValue: value < max ? value : null,
      decoration: InputDecoration(labelText: label),
      items: [
        for (var r = 0; r < max; r++)
          DropdownMenuItem(
            value: r,
            child: Text(
              'Baris ${r + 1}: ${_rowSummary(sheet, r)}',
              overflow: TextOverflow.ellipsis,
            ),
          ),
      ],
      onChanged: (v) => onChanged(v!),
    );
  }

  Widget _columnDropdown({
    required Key key,
    required String label,
    required int? value,
    required SourceSheet sheet,
    required int headerRow,
    required ValueChanged<int?> onChanged,
    bool optional = false,
  }) {
    final cols = sheet.columnCount;
    return DropdownButtonFormField<int?>(
      key: key,
      isExpanded: true,
      initialValue: value != null && value < cols ? value : null,
      decoration: InputDecoration(labelText: label),
      items: [
        if (optional) const DropdownMenuItem<int?>(child: Text('— Tidak ada')),
        for (var c = 0; c < cols; c++)
          DropdownMenuItem<int?>(
            value: c,
            child: Text(
              '${columnName(c)} · ${_headerText(sheet, headerRow, c)}',
              overflow: TextOverflow.ellipsis,
            ),
          ),
      ],
      onChanged: onChanged,
    );
  }

  List<Widget> _tableMapping(BuildContext context, SourceSheet sheet) {
    final m = s.tableMapping;
    void set(TableMapping v) => s.setTableMapping(v);
    return [
      const SectionTitle('Kolom'),
      _rowDropdown(
        key: const Key('import-header-row'),
        label: 'Baris judul kolom',
        value: m.headerRow,
        sheet: sheet,
        onChanged: (r) => set(m.copyWith(headerRow: r)),
      ),
      const SizedBox(height: AppSpacing.md),
      _columnDropdown(
        key: const Key('import-col-title'),
        label: 'Judul kegiatan',
        value: m.titleColumn,
        sheet: sheet,
        headerRow: m.headerRow,
        onChanged: (c) => set(m.copyWith(titleColumn: () => c)),
      ),
      const SizedBox(height: AppSpacing.md),
      _columnDropdown(
        key: const Key('import-col-date'),
        label: 'Tanggal',
        value: m.dateColumn,
        sheet: sheet,
        headerRow: m.headerRow,
        onChanged: (c) => set(m.copyWith(dateColumn: () => c)),
      ),
      const SizedBox(height: AppSpacing.md),
      _columnDropdown(
        key: const Key('import-col-start'),
        label: 'Jam mulai (boleh rentang "07.00-15.00")',
        value: m.startColumn,
        sheet: sheet,
        headerRow: m.headerRow,
        optional: true,
        onChanged: (c) => set(m.copyWith(startColumn: () => c)),
      ),
      const SizedBox(height: AppSpacing.md),
      _columnDropdown(
        key: const Key('import-col-end'),
        label: 'Jam selesai',
        value: m.endColumn,
        sheet: sheet,
        headerRow: m.headerRow,
        optional: true,
        onChanged: (c) => set(m.copyWith(endColumn: () => c)),
      ),
      const SizedBox(height: AppSpacing.md),
      _columnDropdown(
        key: const Key('import-col-category'),
        label: 'Kategori',
        value: m.categoryColumn,
        sheet: sheet,
        headerRow: m.headerRow,
        optional: true,
        onChanged: (c) => set(m.copyWith(categoryColumn: () => c)),
      ),
      const SizedBox(height: AppSpacing.md),
      _columnDropdown(
        key: const Key('import-col-note'),
        label: 'Catatan / lokasi',
        value: m.noteColumn,
        sheet: sheet,
        headerRow: m.headerRow,
        optional: true,
        onChanged: (c) => set(m.copyWith(noteColumn: () => c)),
      ),
      const SectionTitle('Untuk semua baris'),
      _categoryDropdown(
        key: const Key('import-default-category'),
        value: m.defaultCategory,
        onChanged: (c) => set(m.copyWith(defaultCategory: c)),
        label: 'Kategori bila kolom kosong',
      ),
      const SizedBox(height: AppSpacing.md),
      _reminderDropdown(
        value: m.reminder,
        onChanged: (r) => set(m.copyWith(reminder: r)),
      ),
      const SizedBox(height: AppSpacing.md),
      _presetButtons(context),
    ];
  }

  List<Widget> _rosterMapping(BuildContext context, SourceSheet sheet) {
    final m = s.rosterMapping;
    void set(RosterMapping v) => s.setRosterMapping(v);
    final names = rosterNames(sheet, m);
    final codes = s.rosterCodesFound.toList()..sort();
    return [
      const SectionTitle('Struktur roster'),
      _rowDropdown(
        key: const Key('import-date-row'),
        label: 'Baris tanggal',
        value: m.dateRow,
        sheet: sheet,
        onChanged: (r) => set(m.copyWith(dateRow: r)),
      ),
      const SizedBox(height: AppSpacing.md),
      _columnDropdown(
        key: const Key('import-name-col'),
        label: 'Kolom nama',
        value: m.nameColumn,
        sheet: sheet,
        headerRow: m.dateRow,
        onChanged: (c) => set(m.copyWith(nameColumn: c)),
      ),
      const SizedBox(height: AppSpacing.md),
      _columnDropdown(
        key: const Key('import-first-date-col'),
        label: 'Kolom tanggal pertama',
        value: m.firstDateColumn,
        sheet: sheet,
        headerRow: m.dateRow,
        onChanged: (c) => set(m.copyWith(firstDateColumn: c)),
      ),
      const SectionTitle('Nama target'),
      DropdownButtonFormField<String>(
        key: const Key('import-name'),
        isExpanded: true,
        initialValue: names.contains(m.targetName) ? m.targetName : null,
        decoration: const InputDecoration(
          labelText: 'Nama Anda di roster',
          helperText: 'Wajib. Jadwal nama lain tidak diimpor.',
        ),
        items: [
          for (final n in names) DropdownMenuItem(value: n, child: Text(n)),
        ],
        onChanged: (n) => set(m.copyWith(targetName: () => n)),
      ),
      const SectionTitle('Arti kode'),
      if ((m.targetName ?? '').isEmpty)
        const NoticeBanner(message: 'Pilih nama target untuk melihat kodenya.')
      else
        SectionCard(
          children: [
            for (final code in codes)
              DetailRow(
                key: Key('import-code-$code'),
                icon: m.codes[code] == null
                    ? Icons.help_outline
                    : Icons.check_circle_outline,
                label: code,
                value: _codeSummary(m.codes[code]),
                onTap: () => _editCode(code),
              ),
          ],
        ),
      const SizedBox(height: AppSpacing.sm),
      Text(
        'Kode yang tidak dipetakan ditandai bermasalah dan tidak diimpor. '
        'Shift yang berakhir lebih awal dari mulainya otomatis selesai esok '
        'hari. Kode tanpa jam (OFF/Cuti) tanpa pengingat.',
        style: Theme.of(context).textTheme.bodySmall
            ?.copyWith(color: AppColors.textMuted),
      ),
      const SizedBox(height: AppSpacing.md),
      _reminderDropdown(
        value: m.reminder,
        onChanged: (r) => set(m.copyWith(reminder: r)),
        label: 'Pengingat shift',
      ),
      const SizedBox(height: AppSpacing.md),
      _presetButtons(context),
    ];
  }

  String _codeSummary(ShiftMapping? m) {
    if (m == null) return 'Belum dipetakan';
    if (m.allDay || m.startHour == null) return '${m.meaning} · tanpa jam';
    String hm(int h, int min) =>
        '${h.toString().padLeft(2, '0')}.${min.toString().padLeft(2, '0')}';
    final end = m.endHour == null
        ? ''
        : '–${hm(m.endHour!, m.endMinute)}${m.overnight ? ' (esok)' : ''}';
    return '${m.meaning} · ${hm(m.startHour!, m.startMinute)}$end';
  }

  Future<void> _editCode(String code) async {
    final m = s.rosterMapping;
    final result = await showDialog<_CodeResult>(
      context: context,
      builder: (_) => _ShiftCodeDialog(code: code, initial: m.codes[code]),
    );
    if (result == null) return;
    final codes = Map<String, ShiftMapping>.of(m.codes);
    if (result.mapping == null) {
      codes.remove(code);
    } else {
      codes[code] = result.mapping!;
    }
    s.setRosterMapping(m.copyWith(codes: codes));
  }

  // ------------------------------------------------------------ preset

  Widget _presetButtons(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        OutlinedButton.icon(
          key: const Key('import-preset-use'),
          onPressed: _usePreset,
          icon: const Icon(Icons.bookmark_outline),
          label: const Text('Pakai preset'),
        ),
        OutlinedButton.icon(
          key: const Key('import-preset-save'),
          onPressed: _savePreset,
          icon: const Icon(Icons.bookmark_add_outlined),
          label: const Text('Simpan preset'),
        ),
      ],
    );
  }

  Future<void> _usePreset() async {
    final store = AppScope.of(context).importPresets;
    final presets = await store.list(s.presetKind);
    if (!mounted) return;
    final builtIn = s.mode == TableMode.roster
        ? ImportPreset(
            id: 'contoh',
            name: 'Contoh: S/M/OS/OFF/CUTI',
            kind: 'roster',
            body: const RosterMapping(codes: SampleRosterFile.defaultMappings)
                .toJson(),
            updatedAt: DateTime(2026),
          )
        : null;
    final all = [?builtIn, ...presets];
    final picked = await showModalBottomSheet<ImportPreset>(
      context: context,
      isScrollControlled: true,
      builder: (context) => SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                title: Text(
                  'Pilih preset',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
              if (all.isEmpty)
                const ListTile(title: Text('Belum ada preset tersimpan.')),
              for (final p in all)
                ListTile(
                  key: Key('preset-${p.id}'),
                  leading: const Icon(Icons.bookmark_outline),
                  title: Text(p.name),
                  onTap: () => Navigator.pop(context, p),
                  trailing: p.id == 'contoh'
                      ? null
                      : IconButton(
                          tooltip: 'Hapus preset',
                          icon: const Icon(Icons.delete_outline),
                          onPressed: () async {
                            await store.delete(p.id);
                            if (context.mounted) Navigator.pop(context);
                          },
                        ),
                ),
            ],
          ),
        ),
      ),
    );
    if (picked == null) return;
    s.applyPreset(picked.body);
    if (mounted) showStatus(context, 'Preset "${picked.name}" dipakai.');
  }

  Future<void> _savePreset() async {
    final controller = TextEditingController(
      text: s.mode == TableMode.roster
          ? 'Roster ${s.sheet?.name ?? ''}'
          : s.fileName,
    );
    final name = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Simpan preset'),
        content: TextField(
          key: const Key('preset-name'),
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(labelText: 'Nama preset'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Batal'),
          ),
          FilledButton(
            key: const Key('preset-save-ok'),
            onPressed: () => Navigator.pop(context, controller.text),
            child: const Text('Simpan'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (name == null || name.trim().isEmpty || !mounted) return;
    await AppScope.of(context).importPresets
        .save(name: name, kind: s.presetKind, body: s.presetBody());
    if (mounted) showStatus(context, 'Preset "$name" disimpan.');
  }

  // ------------------------------------------------------------ keputusan

  List<Widget> _decisionSection(BuildContext context) {
    final roster = s.format != ImportFormat.ics && s.mode == TableMode.roster;
    final table = s.format != ImportFormat.ics && s.mode == TableMode.table;
    final pending = s.pendingDecisions;
    final needsOrder =
        pending.any((p) => p.contains('urutan tanggal')) ||
        (table && s.tableMapping.dateOrder != null) ||
        (roster && s.rosterMapping.dateOrder != null);
    final needsYear =
        pending.any((p) => p.contains('tahun')) ||
        (table && s.tableMapping.assumedYear != null) ||
        (roster && s.rosterMapping.assumedYear != null);
    final order = table ? s.tableMapping.dateOrder : s.rosterMapping.dateOrder;
    final year = table
        ? s.tableMapping.assumedYear
        : s.rosterMapping.assumedYear;
    final now = s.clock.now();
    return [
      if (needsOrder) ...[
        const SectionTitle('Urutan tanggal'),
        const Text('Ada tanggal seperti 01/02 yang bisa dibaca dua cara.'),
        RadioGroup<DateOrder>(
          groupValue: order,
          onChanged: (v) {
            if (table) {
              s.setTableMapping(s.tableMapping.copyWith(dateOrder: () => v));
            } else {
              s.setRosterMapping(s.rosterMapping.copyWith(dateOrder: () => v));
            }
          },
          child: Column(
            children: [
              for (final o in DateOrder.values)
                RadioListTile<DateOrder>(
                  key: Key('import-order-${o.name}'),
                  value: o,
                  title: Text(o.label),
                ),
            ],
          ),
        ),
      ],
      if (needsYear) ...[
        const SectionTitle('Tahun'),
        DropdownButtonFormField<int>(
          key: const Key('import-year'),
          initialValue: year,
          decoration: const InputDecoration(
            labelText: 'Tahun untuk tanggal tanpa tahun',
          ),
          items: [
            for (var y = now.year - 1; y <= now.year + 2; y++)
              DropdownMenuItem(value: y, child: Text('$y')),
          ],
          onChanged: (y) {
            if (table) {
              s.setTableMapping(s.tableMapping.copyWith(assumedYear: () => y));
            } else {
              s.setRosterMapping(
                s.rosterMapping.copyWith(assumedYear: () => y),
              );
            }
          },
        ),
        if (roster) ...[
          const SizedBox(height: AppSpacing.md),
          DropdownButtonFormField<int>(
            key: const Key('import-month'),
            initialValue: s.rosterMapping.assumedMonth,
            decoration: const InputDecoration(
              labelText: 'Bulan (bila header hanya nomor hari)',
            ),
            items: [
              for (var mo = 1; mo <= 12; mo++)
                DropdownMenuItem(
                  value: mo,
                  child: Text(IdFormat.monthNames[mo - 1]),
                ),
            ],
            onChanged: (mo) => s.setRosterMapping(
              s.rosterMapping.copyWith(assumedMonth: () => mo),
            ),
          ),
        ],
      ],
    ];
  }

  // ------------------------------------------------------------ pembantu

  Widget _categoryDropdown({
    required Key key,
    required Category value,
    required ValueChanged<Category> onChanged,
    String label = 'Kategori',
  }) => DropdownButtonFormField<Category>(
    key: key,
    isExpanded: true,
    initialValue: value,
    decoration: InputDecoration(labelText: label),
    items: [
      for (final c in Category.values)
        DropdownMenuItem(value: c, child: Text(c.label)),
    ],
    onChanged: (c) => onChanged(c!),
  );

  Widget _reminderDropdown({
    required ReminderOption value,
    required ValueChanged<ReminderOption> onChanged,
    String label = 'Pengingat',
  }) => DropdownButtonFormField<ReminderOption>(
    key: const Key('import-reminder'),
    isExpanded: true,
    initialValue: value,
    decoration: InputDecoration(labelText: label),
    items: [
      for (final r in ReminderOption.values)
        DropdownMenuItem(value: r, child: Text(r.label)),
    ],
    onChanged: (r) => onChanged(r!),
  );
}

String _rowSummary(SourceSheet sheet, int row) {
  final texts = sheet.rows[row]
      .where((c) => !c.isEmpty)
      .take(4)
      .map((c) => c.display)
      .join(' | ');
  return texts.isEmpty ? '(kosong)' : texts;
}

String _headerText(SourceSheet sheet, int headerRow, int col) {
  final h = sheet.cell(headerRow, col).display.trim();
  if (h.isNotEmpty) return h;
  final below = sheet.cell(headerRow + 1, col).display.trim();
  return below.isEmpty ? '(kosong)' : 'mis. $below';
}

/// Pratinjau beberapa baris pertama sheet dengan nomor baris dan kolom.
class _SheetPreview extends StatelessWidget {
  const _SheetPreview({required this.sheet, required this.headerRow});

  final SourceSheet sheet;
  final int headerRow;

  @override
  Widget build(BuildContext context) {
    final rows = sheet.rowCount < 8 ? sheet.rowCount : 8;
    final cols = sheet.columnCount < 8 ? sheet.columnCount : 8;
    final style = Theme.of(context).textTheme.bodySmall;
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.field),
      ),
      padding: const EdgeInsets.all(AppSpacing.sm),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Table(
          defaultColumnWidth: const IntrinsicColumnWidth(),
          border: TableBorder.all(color: AppColors.outline, width: 0.5),
          children: [
            TableRow(
              children: [
                const SizedBox(),
                for (var c = 0; c < cols; c++)
                  Padding(
                    padding: const EdgeInsets.all(4),
                    child: Text(columnName(c), style: style),
                  ),
              ],
            ),
            for (var r = 0; r < rows; r++)
              TableRow(
                decoration: r == headerRow
                    ? const BoxDecoration(color: AppColors.primarySoft)
                    : null,
                children: [
                  Padding(
                    padding: const EdgeInsets.all(4),
                    child: Text('${r + 1}', style: style),
                  ),
                  for (var c = 0; c < cols; c++)
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 140),
                      child: Padding(
                        padding: const EdgeInsets.all(4),
                        child: Text(
                          sheet.cell(r, c).display,
                          style: style,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

class _CodeResult {
  const _CodeResult(this.mapping);

  /// Null = hapus pemetaan (kode jadi bermasalah, tidak diimpor).
  final ShiftMapping? mapping;
}

/// Arti satu kode shift: nama, seharian, atau jam mulai/akhir (PRD §13).
class _ShiftCodeDialog extends StatefulWidget {
  const _ShiftCodeDialog({required this.code, this.initial});

  final String code;
  final ShiftMapping? initial;

  @override
  State<_ShiftCodeDialog> createState() => _ShiftCodeDialogState();
}

class _ShiftCodeDialogState extends State<_ShiftCodeDialog> {
  late final TextEditingController _meaning = TextEditingController(
    text: widget.initial?.meaning ?? '',
  );
  late bool _allDay = widget.initial?.allDay ?? false;
  late TimeOfDay? _start = widget.initial?.startHour == null
      ? null
      : TimeOfDay(
          hour: widget.initial!.startHour!,
          minute: widget.initial!.startMinute,
        );
  late TimeOfDay? _end = widget.initial?.endHour == null
      ? null
      : TimeOfDay(
          hour: widget.initial!.endHour!,
          minute: widget.initial!.endMinute,
        );
  String? _error;

  @override
  void dispose() {
    _meaning.dispose();
    super.dispose();
  }

  String _fmt(TimeOfDay? t) => t == null
      ? 'Pilih'
      : '${t.hour.toString().padLeft(2, '0')}.${t.minute.toString().padLeft(2, '0')}';

  Future<void> _pick(bool start) async {
    final t = await showTimePicker(
      context: context,
      initialTime:
          (start ? _start : _end) ?? const TimeOfDay(hour: 7, minute: 0),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
        child: child!,
      ),
    );
    if (t == null) return;
    setState(() => start ? _start = t : _end = t);
  }

  void _save() {
    final meaning = _meaning.text.trim();
    if (meaning.isEmpty) {
      setState(() => _error = 'Isi arti kode, mis. "Shift pagi".');
      return;
    }
    if (!_allDay && _start == null) {
      setState(() => _error = 'Pilih jam mulai, atau nyalakan Tanpa jam.');
      return;
    }
    Navigator.of(context).pop(
      _CodeResult(
        ShiftMapping(
          code: widget.code,
          meaning: meaning,
          allDay: _allDay,
          startHour: _allDay ? null : _start!.hour,
          startMinute: _allDay ? 0 : _start!.minute,
          endHour: _allDay ? null : _end?.hour,
          endMinute: _allDay ? 0 : (_end?.minute ?? 0),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final overnight =
        !_allDay &&
        _start != null &&
        _end != null &&
        (_end!.hour * 60 + _end!.minute) <=
            (_start!.hour * 60 + _start!.minute);
    return AlertDialog(
      title: Text('Kode "${widget.code}"'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              key: const Key('code-meaning'),
              controller: _meaning,
              autofocus: true,
              decoration: const InputDecoration(labelText: 'Arti'),
            ),
            SwitchListTile(
              key: const Key('code-allday'),
              contentPadding: EdgeInsets.zero,
              value: _allDay,
              onChanged: (v) => setState(() => _allDay = v),
              title: const Text('Tanpa jam (mis. OFF, Cuti)'),
            ),
            if (!_allDay) ...[
              ListTile(
                key: const Key('code-start'),
                contentPadding: EdgeInsets.zero,
                title: const Text('Jam mulai'),
                trailing: Text(_fmt(_start)),
                onTap: () => _pick(true),
              ),
              ListTile(
                key: const Key('code-end'),
                contentPadding: EdgeInsets.zero,
                title: const Text('Jam selesai (opsional)'),
                trailing: Text(_fmt(_end)),
                onTap: () => _pick(false),
              ),
              if (overnight)
                const NoticeBanner(
                  icon: Icons.nights_stay_outlined,
                  message: 'Berakhir esok hari (shift malam).',
                ),
            ],
            if (_error != null) ...[
              const SizedBox(height: AppSpacing.sm),
              Text(_error!, style: const TextStyle(color: AppColors.danger)),
            ],
          ],
        ),
      ),
      actions: [
        if (widget.initial != null)
          TextButton(
            onPressed: () => Navigator.of(context).pop(const _CodeResult(null)),
            child: const Text('Hapus arti'),
          ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Batal'),
        ),
        FilledButton(
          key: const Key('code-save'),
          onPressed: _save,
          child: const Text('Simpan'),
        ),
      ],
    );
  }
}
