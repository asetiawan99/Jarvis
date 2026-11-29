import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../../domain/import/ics.dart';

bool _loaded = false;

void _ensureTz() {
  if (_loaded) return;
  tzdata.initializeTimeZones();
  _loaded = true;
}

/// Pengubah waktu ICS ke jam dinding zona perangkat (PRD §8, §13):
/// - UTC (akhiran Z) dan TZID mempertahankan instant sumber;
/// - waktu mengambang dan tanggal saja dibaca apa adanya.
///
/// [deviceZone] = ID IANA perangkat (mis. Asia/Makassar). Bila TZID tidak
/// dikenal database tz, jam dinding dipakai apa adanya.
DateTime Function(IcsDateTime) icsConverter(String deviceZone) {
  _ensureTz();
  tz.Location? device;
  try {
    device = tz.getLocation(deviceZone);
  } on Object {
    device = null;
  }
  DateTime toDevice(tz.TZDateTime t) {
    final d = device == null ? t.toLocal() : tz.TZDateTime.from(t, device);
    return DateTime(d.year, d.month, d.day, d.hour, d.minute, d.second);
  }

  return (IcsDateTime t) {
    final w = t.wall;
    if (t.dateOnly) return DateTime(w.year, w.month, w.day);
    if (t.isUtc) {
      return toDevice(
        tz.TZDateTime.utc(w.year, w.month, w.day, w.hour, w.minute, w.second),
      );
    }
    final id = t.tzid;
    if (id != null) {
      try {
        final loc = tz.getLocation(_windowsZone[id] ?? id);
        return toDevice(
          tz.TZDateTime(
            loc,
            w.year,
            w.month,
            w.day,
            w.hour,
            w.minute,
            w.second,
          ),
        );
      } on Object {
        return w;
      }
    }
    return w;
  };
}

/// Nama zona gaya Windows/Outlook yang umum di Indonesia.
const _windowsZone = {
  'SE Asia Standard Time': 'Asia/Jakarta',
  'Singapore Standard Time': 'Asia/Singapore',
  'Tokyo Standard Time': 'Asia/Tokyo',
  'UTC': 'UTC',
};
