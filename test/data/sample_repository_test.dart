import 'package:flutter_test/flutter_test.dart';
import 'package:jarvis/data/sample_agenda_repository.dart';
import 'package:jarvis/domain/clock.dart';
import 'package:jarvis/domain/models.dart';

import 'repository_contract.dart';

void main() {
  final now = DateTime(2026, 11, 27, 7);

  test('data contoh berlabel dan berisi kegiatan mockup', () async {
    final seeded = SampleAgendaRepository(FixedClock(now));
    expect(seeded.isSampleData, isTrue);
    final today = await seeded.occurrencesBetween(
      DateTime(2026, 11, 27),
      DateTime(2026, 11, 28),
    );
    expect(today.map((o) => o.title), contains('Inspeksi SP 21'));
    expect(nextUpcoming(today, now)!.title, 'Inspeksi SP 21');
  });

  group('kontrak repository (memori)', () {
    runRepositoryContract(
      (clock) async => SampleAgendaRepository(clock, seed: false),
    );
  });
}
