import 'dart:math';

DateTime day(DateTime date) => DateTime(date.year, date.month, date.day);
DateTime shift(DateTime date, int days) =>
    DateTime(date.year, date.month, date.day + days);

String clean(String value) => value.trim().replaceAll(RegExp(r'\s+'), ' ');

int? parseGrams(String input) {
  final parts = input.trim().replaceAll(',', '.').split('.');
  if (parts.length > 2 || !RegExp(r'^\d{1,4}$').hasMatch(parts.first)) {
    return null;
  }
  final fraction = parts.length == 1 ? '0' : parts.last;
  if (!RegExp(r'^\d{1,3}$').hasMatch(fraction)) return null;
  final grams =
      int.parse(parts.first) * 1000 + int.parse(fraction.padRight(3, '0'));
  return grams == 0 ? null : grams;
}

String kg(int grams) {
  final fraction = (grams.abs() % 1000)
      .toString()
      .padLeft(3, '0')
      .replaceFirst(RegExp(r'0+$'), '');
  final whole = grams.abs() ~/ 1000;
  return '${grams < 0 ? '−' : ''}$whole${fraction.isEmpty ? '' : ',$fraction'}';
}

typedef Json = Map<String, dynamic>;

class Lift {
  Lift(String title, this.grams, this.reps) : name = clean(title) {
    if (name.isEmpty ||
        grams < 1 ||
        grams > 9999999 ||
        reps < 1 ||
        reps > 999) {
      throw ArgumentError('Некорректный подход');
    }
  }
  final String name;
  final int grams;
  final int reps;
  String get key => name.toLowerCase();
  int get volume => grams * reps;
  Json toJson() => {'name': name, 'grams': grams, 'reps': reps};
  factory Lift.fromJson(Json json) =>
      Lift(json['name'], json['grams'], json['reps']);
}

class Workout {
  Workout(this.id, DateTime date, String title, Iterable<Lift> lifts)
    : date = day(date),
      title = clean(title),
      sets = List.unmodifiable(lifts) {
    if (id.isEmpty || this.title.isEmpty || sets.isEmpty) {
      throw ArgumentError('Пустая тренировка');
    }
  }
  final String id;
  final DateTime date;
  final String title;
  final List<Lift> sets;
  int get volume => sets.fold(0, (total, s) => total + s.volume);
  Map<String, List<Lift>> get groups {
    final grouped = <String, List<Lift>>{};
    for (final s in sets) {
      (grouped[s.key] ??= []).add(s);
    }
    return grouped;
  }

  Json toJson() => {
    'id': id,
    'date': date.toIso8601String().split('T').first,
    'title': title,
    'sets': sets.map((s) => s.toJson()).toList(),
  };
  factory Workout.fromJson(Json json) => Workout(
    json['id'],
    DateTime.parse(json['date']),
    json['title'],
    (json['sets'] as List).cast<Json>().map(Lift.fromJson),
  );
}

class SessionStats {
  SessionStats(this.workout, List<Lift> sets)
    : volume = sets.fold(0, (v, s) => v + s.volume),
      peak = sets.map((s) => s.grams).reduce(max),
      count = sets.length;
  final Workout workout;
  final int volume;
  final int peak;
  final int count;
}

List<Workout> sorted(Iterable<Workout> items) => items.toList()
  ..sort((a, b) {
    final byDate = b.date.compareTo(a.date);
    return byDate != 0 ? byDate : b.id.compareTo(a.id);
  });

/// Each point represents a session, including separate sessions on the same day.
List<SessionStats> progress(Iterable<Workout> items, String name) {
  final key = clean(name).toLowerCase();
  final result = <SessionStats>[];
  for (final item in sorted(items).reversed) {
    final matches = item.sets.where((s) => s.key == key).toList();
    if (matches.isNotEmpty) result.add(SessionStats(item, matches));
  }
  return result;
}

List<int> weekVolumes(Iterable<Workout> items, DateTime today) {
  final monday = shift(today, 1 - today.weekday);
  final next = shift(monday, 7);
  final result = List.filled(7, 0);
  for (final item in items) {
    if (!item.date.isBefore(monday) && item.date.isBefore(next)) {
      result[item.date.weekday - 1] += item.volume;
    }
  }
  return result;
}
