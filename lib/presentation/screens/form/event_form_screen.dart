import 'package:flutter/material.dart';

import '../../../app/app_scope.dart';
import '../../../domain/category_catalog.dart';
import '../../../domain/clock.dart';
import '../../../domain/models.dart';
import '../../../domain/recurrence.dart';
import '../../components/dialogs.dart';
import '../../components/layout.dart';
import '../../format/id_format.dart';
import '../../theme/tokens.dart';
import '../../reminder_feedback.dart';

enum FormMode { create, edit, draft }

/// UI-05 Tambah dan edit kegiatan. Mode draf mengubah draf chat tanpa
/// menyimpan ke agenda.
class EventFormScreen extends StatefulWidget {
  const EventFormScreen._({
    required this.mode,
    this.occurrence,
    this.initialSpec,
    this.initialDate,
    super.key,
  });

  factory EventFormScreen.create({DateTime? initialDate, Key? key}) =>
      EventFormScreen._(
        mode: FormMode.create,
        initialDate: initialDate,
        key: key,
      );

  factory EventFormScreen.edit({required Occurrence occurrence, Key? key}) =>
      EventFormScreen._(mode: FormMode.edit, occurrence: occurrence, key: key);

  factory EventFormScreen.draft({required EventSpec spec, Key? key}) =>
      EventFormScreen._(mode: FormMode.draft, initialSpec: spec, key: key);

  final FormMode mode;
  final Occurrence? occurrence;
  final EventSpec? initialSpec;
  final DateTime? initialDate;

  @override
  State<EventFormScreen> createState() => _EventFormScreenState();
}

class _EventFormScreenState extends State<EventFormScreen> {
  final _title = TextEditingController();
  final _note = TextEditingController();
  late DateTime _date;
  late TimeOfDay _startTime;
  TimeOfDay? _endTime;
  bool _endNextDay = false;
  bool _allDay = false;
  Category _category = Category.pribadi;
  RepeatFrequency _frequency = RepeatFrequency.none;
  int _interval = 1;
  Set<int> _weekdays = {};
  DateTime? _until;
  ReminderOption _reminder = ReminderOption.atStart;

  /// Notifikasi atau alarm. Mengikuti bawaan kategori sampai pengguna
  /// memilih sendiri.
  AlertType _alert = AlertType.notification;
  bool _alertChosen = false;
  bool _dirty = false;
  bool _saving = false;
  bool _initialized = false;
  Map<String, String> _errors = const {};

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) return;
    _initialized = true;
    final now = AppScope.of(context).clock.now();
    final spec = widget.occurrence?.details ?? widget.initialSpec;
    if (spec != null) {
      _title.text = spec.title;
      _note.text = spec.note;
      _date = dateOnly(spec.start);
      _startTime = TimeOfDay.fromDateTime(spec.start);
      _allDay = spec.allDay;
      final end = spec.end;
      if (end != null && !spec.allDay) {
        _endTime = TimeOfDay.fromDateTime(end);
        _endNextDay = !isSameDay(end, spec.start);
      }
      _category = spec.category;
      _frequency = spec.repeat.frequency;
      _interval = spec.repeat.interval;
      _weekdays = {...spec.repeat.weekdays};
      _until = spec.repeat.until;
      _reminder = spec.reminder;
      _alert = spec.alert;
      // Draf chat/impor membawa bawaan kategori; kegiatan tersimpan membawa
      // pilihan pengguna.
      _alertChosen = widget.occurrence != null;
    } else {
      _alert = defaultAlertFor(_category);
      final base = widget.initialDate ?? now;
      _date = dateOnly(base);
      // Jam awal: jam bulat berikutnya. Pengguna tetap memilih/meninjau.
      final nextHour = (now.hour + 1).clamp(0, 23);
      _startTime = TimeOfDay(hour: nextHour, minute: 0);
    }
    _title.addListener(_markDirty);
    _note.addListener(_markDirty);
  }

  @override
  void dispose() {
    _title.dispose();
    _note.dispose();
    super.dispose();
  }

  void _markDirty() {
    if (!_dirty) setState(() => _dirty = true);
  }

  void _update(VoidCallback change) {
    setState(() {
      change();
      _dirty = true;
    });
  }

  EventSpec _buildSpec() {
    final start = _allDay
        ? DateTime(_date.year, _date.month, _date.day)
        : DateTime(
            _date.year,
            _date.month,
            _date.day,
            _startTime.hour,
            _startTime.minute,
          );
    DateTime? end;
    final endTime = _endTime;
    if (!_allDay && endTime != null) {
      end = DateTime(
        _date.year,
        _date.month,
        _date.day + (_endNextDay ? 1 : 0),
        endTime.hour,
        endTime.minute,
      );
    }
    return EventSpec(
      title: _title.text.trim(),
      category: _category,
      note: _note.text.trim(),
      start: start,
      end: end,
      allDay: _allDay,
      repeat: RepeatRule(
        frequency: _frequency,
        interval: _interval,
        weekdays: _frequency == RepeatFrequency.weekly ? _weekdays : const {},
        until: _frequency == RepeatFrequency.none ? null : _until,
      ),
      reminder: _allDay ? ReminderOption.none : _reminder,
      zoneLabel: AppScope.of(context).clock.zoneLabel,
      alert: _alert,
    );
  }

  Future<void> _save() async {
    if (_saving) return;
    final spec = _buildSpec();
    final validation = validateSpec(spec);
    setState(() => _errors = validation.errors);
    if (!validation.isValid) {
      showStatus(context, validation.errors.values.first);
      return;
    }
    if (widget.mode == FormMode.draft) {
      _dirty = false;
      Navigator.of(context).pop(spec);
      return;
    }

    final services = AppScope.of(context);
    final repo = services.repository;
    final now = services.clock.now();
    final occ = widget.occurrence;

    // Jadwal yang sudah lewat: tawarkan ubah waktu atau simpan sebagai
    // terlewat tanpa alarm lampau (PRD §8). Tidak dipindah otomatis.
    final pastRef = spec.allDay ? dateOnly(now) : now;
    final isPast = spec.start.isBefore(pastRef) && !(occ?.isDone ?? false);
    if (isPast) {
      final keep = await confirmAction(
        context,
        title: 'Waktunya sudah lewat',
        message:
            '${IdFormat.fullDate(spec.start)}'
            '${spec.allDay ? '' : ' pukul ${IdFormat.time(spec.start)}'} '
            'sudah lewat. Simpan sebagai kegiatan terlewat tanpa alarm, '
            'atau ubah waktunya.',
        confirmLabel: 'Simpan sebagai terlewat',
        cancelLabel: 'Ubah waktu',
      );
      if (!keep || !mounted) return;
    }

    // Bentrok: peringatkan, tetapi boleh disimpan (PRD §9).
    final day = dateOnly(spec.start);
    final sameDay = await repo.occurrencesBetween(
      day,
      DateTime(day.year, day.month, day.day + 1),
    );
    final clash = sameDay
        .where(
          (o) => o.id != occ?.id && o.isActive && overlaps(o.details, spec),
        )
        .toList();
    if (clash.isNotEmpty && mounted) {
      final ok = await confirmAction(
        context,
        title: 'Waktu bentrok',
        message:
            'Bertabrakan dengan: '
            '${clash.map((o) => '${o.title} (${IdFormat.timeRange(o)})').join(', ')}. '
            'Tetap simpan?',
        confirmLabel: 'Tetap simpan',
        cancelLabel: 'Tinjau',
      );
      if (!ok || !mounted) return;
    }

    var scope = EditScope.thisOccurrence;
    if (occ != null && occ.isRecurring && mounted) {
      final picked = await chooseScope(
        context,
        title: 'Simpan perubahan',
        actionLabel: 'Ubah',
        seriesNote:
            'Ubah seluruh rangkaian hanya mengganti kemunculan yang belum '
            'selesai. Riwayat selesai tetap dipertahankan.',
      );
      if (picked == null) return;
      scope = picked;
    }

    setState(() => _saving = true);
    try {
      if (occ == null) {
        await repo.createEvent(spec);
      } else {
        await repo.updateEvent(occ.id, spec, scope);
      }
      if (!mounted) return;
      _dirty = false;
      final services = AppScope.of(context);
      final messenger = ScaffoldMessenger.of(context);
      final navigator = Navigator.of(context);
      final feedback = ReminderFeedback.afterSave(
        services,
        spec,
        services.clock.now(),
      );
      navigator.pop();
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              '${occ == null ? 'Tersimpan' : 'Perubahan disimpan'}: '
              '${spec.title}. $feedback',
            ),
          ),
        );
      final rootContext = services.navigatorKey.currentContext;
      if (rootContext != null && rootContext.mounted) {
        await ReminderFeedback.maybeAskPermission(rootContext);
      }
    } on Object catch (e) {
      if (mounted) showStatus(context, 'Gagal menyimpan: $e');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(_date.year - 2),
      lastDate: DateTime(_date.year + 3),
      helpText: 'Tanggal kegiatan',
      cancelText: 'Batal',
      confirmText: 'Pilih',
    );
    if (picked != null) _update(() => _date = dateOnly(picked));
  }

  Future<TimeOfDay?> _pickTime(TimeOfDay initial, String help) {
    return showTimePicker(
      context: context,
      initialTime: initial,
      helpText: help,
      cancelText: 'Batal',
      confirmText: 'Pilih',
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
        child: child!,
      ),
    );
  }

  Future<void> _pickUntil() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _until ?? DateTime(_date.year, _date.month + 3, _date.day),
      firstDate: _date,
      lastDate: DateTime(_date.year + 5),
      helpText: 'Ulangi sampai',
      cancelText: 'Batal',
      confirmText: 'Pilih',
    );
    if (picked != null) _update(() => _until = dateOnly(picked));
  }

  String _fmt(TimeOfDay t) =>
      '${t.hour.toString().padLeft(2, '0')}.${t.minute.toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final title = switch (widget.mode) {
      FormMode.create => 'Tambah kegiatan',
      FormMode.edit => 'Ubah kegiatan',
      FormMode.draft => 'Ubah draf',
    };
    final endBeforeStart =
        _endTime != null &&
        (_endTime!.hour * 60 + _endTime!.minute) <=
            (_startTime.hour * 60 + _startTime.minute);
    final notice = skipNotice(_buildSpecSafe());

    return PopScope(
      canPop: !_dirty,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final discard = await confirmDiscard(context);
        if (discard && context.mounted) {
          _dirty = false;
          Navigator.of(context).pop();
        }
      },
      child: Scaffold(
        appBar: ScreenHeader(title: title),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.screen,
            0,
            AppSpacing.screen,
            AppSpacing.xxxl,
          ),
          children: [
            if (widget.mode == FormMode.draft)
              const Padding(
                padding: EdgeInsets.only(bottom: AppSpacing.md),
                child: NoticeBanner(
                  message:
                      'Mengubah draf chat. Belum disimpan ke agenda sampai '
                      'kamu menekan Simpan di chat.',
                ),
              ),
            TextField(
              key: const Key('form-title'),
              controller: _title,
              textCapitalization: TextCapitalization.sentences,
              textInputAction: TextInputAction.next,
              decoration: InputDecoration(
                labelText: 'Judul',
                hintText: 'Misalnya: Inspeksi SP 21',
                errorText: _errors['title'],
              ),
            ),
            const SectionTitle('Waktu'),
            SectionCard(
              children: [
                DetailRow(
                  key: const Key('form-date'),
                  icon: Icons.calendar_today_outlined,
                  label: 'Tanggal',
                  value: IdFormat.fullDate(_date),
                  onTap: _pickDate,
                ),
                SwitchListTile(
                  key: const Key('form-allday'),
                  secondary: const Icon(Icons.wb_sunny_outlined),
                  title: const Text('Tanpa jam'),
                  value: _allDay,
                  onChanged: (v) => _update(() => _allDay = v),
                ),
                if (!_allDay) ...[
                  DetailRow(
                    key: const Key('form-start'),
                    icon: Icons.schedule,
                    label: 'Jam mulai',
                    value: _fmt(_startTime),
                    onTap: () async {
                      final t = await _pickTime(_startTime, 'Jam mulai');
                      if (t != null) _update(() => _startTime = t);
                    },
                  ),
                  DetailRow(
                    key: const Key('form-end'),
                    icon: Icons.timelapse,
                    label: 'Jam akhir (opsional)',
                    value: _endTime == null ? 'Tidak ada' : _fmt(_endTime!),
                    onTap: () async {
                      final t = await _pickTime(
                        _endTime ??
                            TimeOfDay(
                              hour: (_startTime.hour + 1) % 24,
                              minute: _startTime.minute,
                            ),
                        'Jam akhir',
                      );
                      if (t != null) _update(() => _endTime = t);
                    },
                  ),
                  if (_endTime != null) ...[
                    if (endBeforeStart)
                      CheckboxListTile(
                        key: const Key('form-next-day'),
                        value: _endNextDay,
                        onChanged: (v) =>
                            _update(() => _endNextDay = v ?? false),
                        title: const Text('Berakhir esok hari (shift malam)'),
                      ),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton(
                        onPressed: () => _update(() {
                          _endTime = null;
                          _endNextDay = false;
                        }),
                        child: const Text('Hapus jam akhir'),
                      ),
                    ),
                  ],
                ],
              ],
            ),
            if (_errors['end'] != null)
              Padding(
                padding: const EdgeInsets.only(top: 6, left: 12),
                child: Text(
                  _errors['end']!,
                  style: text.bodySmall?.copyWith(color: AppColors.danger),
                ),
              ),
            const SectionTitle('Kategori'),
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              children: [
                for (final c in Category.values)
                  ChoiceChip(
                    key: Key('form-cat-${c.name}'),
                    avatar: Icon(
                      CategoryStyle.of(c).icon,
                      size: 18,
                      color: CategoryStyle.of(c).foreground,
                    ),
                    label: Text(c.label),
                    selected: _category == c,
                    selectedColor: CategoryStyle.of(c).background,
                    side: BorderSide(
                      color: _category == c
                          ? CategoryStyle.of(c).dot
                          : AppColors.outline,
                    ),
                    onSelected: (_) => _update(() {
                      _category = c;
                      if (!_alertChosen) _alert = defaultAlertFor(c);
                    }),
                  ),
              ],
            ),
            const SectionTitle('Ulangi'),
            DropdownButtonFormField<RepeatFrequency>(
              isExpanded: true,
              key: const Key('form-repeat'),
              initialValue: _frequency,
              decoration: const InputDecoration(labelText: 'Pengulangan'),
              items: [
                for (final f in RepeatFrequency.values)
                  DropdownMenuItem(value: f, child: Text(f.label)),
              ],
              onChanged: (f) =>
                  _update(() => _frequency = f ?? RepeatFrequency.none),
            ),
            if (_frequency != RepeatFrequency.none) ...[
              const SizedBox(height: AppSpacing.md),
              DropdownButtonFormField<int>(
                isExpanded: true,
                initialValue: _interval,
                decoration: const InputDecoration(labelText: 'Setiap'),
                items: [
                  for (var i = 1; i <= 6; i++)
                    DropdownMenuItem(
                      value: i,
                      child: Text(
                        '$i ${switch (_frequency) {
                          RepeatFrequency.daily => 'hari',
                          RepeatFrequency.weekly => 'minggu',
                          RepeatFrequency.monthly => 'bulan',
                          _ => 'tahun',
                        }}',
                      ),
                    ),
                ],
                onChanged: (v) => _update(() => _interval = v ?? 1),
              ),
              if (_frequency == RepeatFrequency.weekly) ...[
                const SizedBox(height: AppSpacing.md),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (var d = 1; d <= 7; d++)
                      FilterChip(
                        label: Text(weekdayShortNames[d - 1]),
                        selected:
                            _weekdays.contains(d) ||
                            (_weekdays.isEmpty && _date.weekday == d),
                        onSelected: (on) => _update(() {
                          final next = _weekdays.isEmpty
                              ? {_date.weekday}
                              : {..._weekdays};
                          on ? next.add(d) : next.remove(d);
                          _weekdays = next;
                        }),
                      ),
                  ],
                ),
              ],
              const SizedBox(height: AppSpacing.sm),
              SectionCard(
                children: [
                  DetailRow(
                    icon: Icons.event_busy_outlined,
                    label: 'Ulangi sampai',
                    value: _until == null
                        ? 'Tanpa batas'
                        : IdFormat.date(_until!),
                    onTap: _pickUntil,
                  ),
                ],
              ),
              if (notice != null) ...[
                const SizedBox(height: AppSpacing.sm),
                NoticeBanner(message: notice),
              ],
              if (_errors['repeat'] != null)
                Padding(
                  padding: const EdgeInsets.only(top: 6, left: 12),
                  child: Text(
                    _errors['repeat']!,
                    style: text.bodySmall?.copyWith(color: AppColors.danger),
                  ),
                ),
            ],
            const SectionTitle('Pengingat'),
            if (_allDay)
              const NoticeBanner(
                message: 'Kegiatan tanpa jam tidak mengirim pengingat.',
              )
            else ...[
              DropdownButtonFormField<ReminderOption>(
                isExpanded: true,
                key: const Key('form-reminder'),
                initialValue: _reminder,
                decoration: const InputDecoration(labelText: 'Ingatkan'),
                items: [
                  for (final r in ReminderOption.values)
                    DropdownMenuItem(value: r, child: Text(r.label)),
                ],
                onChanged: (r) =>
                    _update(() => _reminder = r ?? ReminderOption.atStart),
              ),
              if (_reminder != ReminderOption.none) ...[
                const SizedBox(height: AppSpacing.md),
                SizedBox(
                  width: double.infinity,
                  child: SegmentedButton<AlertType>(
                    key: const Key('form-alert'),
                    segments: const [
                      ButtonSegment(
                        value: AlertType.notification,
                        label: Text('Notifikasi'),
                        icon: Icon(Icons.notifications_outlined),
                      ),
                      ButtonSegment(
                        value: AlertType.alarm,
                        label: Text('Alarm'),
                        icon: Icon(Icons.alarm),
                      ),
                    ],
                    selected: {_alert},
                    onSelectionChanged: (s) => _update(() {
                      _alert = s.first;
                      _alertChosen = true;
                    }),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(top: 6, left: 4),
                  child: Text(
                    _alert == AlertType.alarm
                        ? 'Layar alarm penuh, berbunyi walau HP senyap sampai '
                              'dimatikan (maks. 10 menit).'
                        : 'Notifikasi biasa; saat HP getar/senyap hanya '
                              'bergetar.',
                    style: text.bodySmall?.copyWith(color: AppColors.textMuted),
                  ),
                ),
              ],
            ],
            const SectionTitle('Catatan'),
            TextField(
              key: const Key('form-note'),
              controller: _note,
              minLines: 2,
              maxLines: 5,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(hintText: 'Opsional'),
            ),
            const SizedBox(height: AppSpacing.xxl),
            FilledButton(
              key: const Key('form-save'),
              onPressed: _saving ? null : _save,
              child: Text(
                widget.mode == FormMode.draft ? 'Pakai perubahan' : 'Simpan',
              ),
            ),
          ],
        ),
      ),
    );
  }

  EventSpec _buildSpecSafe() => EventSpec(
    title: '',
    start: DateTime(_date.year, _date.month, _date.day),
    repeat: RepeatRule(frequency: _frequency),
  );
}
