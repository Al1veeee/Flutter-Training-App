import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:repnote/domain.dart';
import 'package:repnote/journal.dart';

void main() {
  final now = DateTime(2026, 1, 1);
  Workout entry(String id, int offset, int grams) =>
      Workout(id, shift(now, offset), 'Зал', [
        Lift('Жим лёжа', grams, 10),
        Lift('жим  лёжа', 20000, 2),
        Lift('Тяга', 90000, 1),
      ]);

  test('Decimal input works in both locales without floating point loss', () {
    expect(parseGrams('62,125'), 62125);
    expect(parseGrams(' 2.5 '), 2500);
    expect(kg(2500), '2,5');
    for (final n in [1, 100, 1000, 28250, 9999999]) {
      expect(parseGrams(kg(n)), n);
    }
    for (final s in [
      '-5',
      '',
      '0',
      '0.000',
      '1.9999',
      'NaN',
      '1.2.3',
      '1e2',
      '10000',
    ]) {
      expect(parseGrams(s), isNull, reason: s);
    }
  });
  test('Invalid sets and empty workouts cannot be created', () {
    expect(() => Lift(' ', 100, 2), throwsArgumentError);
    expect(() => Lift('A', 1, 0), throwsArgumentError);
    expect(() => Lift('A', -1, 2), throwsArgumentError);
    expect(() => Workout('id', now, 'Title', []), throwsArgumentError);
  });
  test('Sessions are chronological and aggregate only matching exercises', () {
    final first = entry('1', -1, 40000);
    final second = entry('2', 0, 60000);
    final third = entry('3', 0, 61000);
    final series = progress([third, first, second], '  ЖИМ лёжа  ');
    expect(first.volume, 530000);
    expect(first.groups.length, 2);
    expect(series.map((s) => s.peak), [40000, 60000, 61000]);
    expect(series.last.volume, 650000);
    expect(series.last.count, 2);
    expect(progress([first], 'Присед'), isEmpty);
  });
  test('Week spans year boundary and adds two sessions on the same day', () {
    final days = weekVolumes([
      entry('a', -4, 1),
      entry('b', -3, 1000),
      entry('c', 0, 2000),
      entry('d', 0, 1000),
      entry('e', 4, 1000),
    ], now);
    expect(days, [140000, 0, 0, 290000, 0, 0, 0]);
  });
  late Directory dir;
  late FileStore store;
  setUp(() async {
    dir = await Directory.systemTemp.createTemp('repnote-test-');
    store = FileStore(() async => dir);
  });
  tearDown(() async => dir.delete(recursive: true));
  test('Save, reload, edit, demo isolation, delete', () async {
    final journal = Journal(store, await store.read());
    addTearDown(journal.close);
    await journal.save(entry('1', 0, 30000));
    await journal.save(entry('1', 0, 40000));
    expect((await store.read()).single.volume, 530000);
    journal.demo(now);
    await journal.delete(journal.state.items.first.id);
    await journal.save(entry('2', 0, 10000));
    journal.exitDemo();
    expect(journal.state.items.single.volume, 530000);
    expect((await store.read()).single.id, '1');
    await journal.delete('1');
    expect(await store.read(), isEmpty);
  });
  test('Unknown data is preserved when the reader cannot parse it', () async {
    final file = File('${dir.path}/repnote.json');
    await file.writeAsString('{"schema":12}');
    await expectLater(store.read(), throwsFormatException);
    expect(await file.readAsString(), '{"schema":12}');
  });
  test('Failed storage does not advance visible state', () async {
    final journal = Journal(
      FileStore(() async => throw const FileSystemException()),
      [],
    );
    addTearDown(journal.close);
    await expectLater(
      journal.save(entry('1', 0, 1)),
      throwsA(isA<FileSystemException>()),
    );
    expect(journal.state.items, isEmpty);
  });
}
