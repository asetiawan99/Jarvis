import 'clock.dart';
import 'models.dart';

/// Serialisasi JSON untuk [EventSpec] dan ringkasan [Occurrence]
/// (riwayat chat). Waktu memakai jam lokal (`localKey`).
abstract final class SpecJson {
  static Map<String, Object?> encode(EventSpec s) => {
    'title': s.title,
    'category': s.category.name,
    'note': s.note,
    'start': localKey(s.start),
    'end': s.end == null ? null : localKey(s.end!),
    'allDay': s.allDay,
    'repeat': {
      'freq': s.repeat.frequency.name,
      'interval': s.repeat.interval,
      'weekdays': s.repeat.weekdays.toList()..sort(),
      'until': s.repeat.until == null ? null : localKey(s.repeat.until!),
    },
    'reminder': s.reminder.name,
    'zone': s.zoneLabel,
    'alert': s.alert.name,
  };

  static EventSpec decode(Map<String, Object?> j) {
    final r = (j['repeat'] as Map?)?.cast<String, Object?>() ?? const {};
    final until = r['until'] as String?;
    final end = j['end'] as String?;
    return EventSpec(
      title: j['title']! as String,
      category: Category.byId(j['category']! as String),
      note: (j['note'] as String?) ?? '',
      start: parseLocalKey(j['start']! as String),
      end: end == null ? null : parseLocalKey(end),
      allDay: j['allDay'] == true,
      repeat: RepeatRule(
        frequency: RepeatFrequency.values.byName(
          (r['freq'] as String?) ?? RepeatFrequency.none.name,
        ),
        interval: (r['interval'] as int?) ?? 1,
        weekdays: {
          for (final d in (r['weekdays'] as List?) ?? const []) d as int,
        },
        until: until == null ? null : parseLocalKey(until),
      ),
      reminder: ReminderOption.values.byName(
        (j['reminder'] as String?) ?? ReminderOption.atStart.name,
      ),
      zoneLabel: (j['zone'] as String?) ?? '',
      alert: AlertType.values.asNameMap()[j['alert']] ?? AlertType.notification,
    );
  }

  static Map<String, Object?> encodeOccurrence(Occurrence o) => {
    'id': o.id,
    'eventId': o.eventId,
    'originalStart': localKey(o.originalStart),
    'status': o.status.name,
    'spec': encode(o.details),
  };

  static Occurrence decodeOccurrence(Map<String, Object?> j) => Occurrence(
    id: j['id']! as String,
    eventId: j['eventId']! as String,
    originalStart: parseLocalKey(j['originalStart']! as String),
    status: OccurrenceStatus.values.byName(j['status']! as String),
    details: decode((j['spec']! as Map).cast<String, Object?>()),
  );
}
