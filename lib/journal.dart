import 'dart:convert';
import 'dart:io';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter/services.dart';

import 'domain.dart';

abstract interface class JournalStore {
  Future<List<Workout>> read();
  Future<void> write(List<Workout> items);
}

/// Write next to the destination first. The rename replaces a complete snapshot.
class FileStore implements JournalStore {
  FileStore(this.directory);
  final Future<Directory> Function() directory;
  factory FileStore.device() => FileStore(() async {
    const channel = MethodChannel('repnote/storage');
    final path = await channel.invokeMethod<String>('directory');
    if (path == null || path.isEmpty) throw const FileSystemException();
    return Directory(path);
  });

  Future<File> _file() async =>
      File('${(await directory()).path}/repnote.json');

  @override
  Future<List<Workout>> read() async {
    final file = await _file();
    if (!await file.exists()) return [];
    final data = jsonDecode(await file.readAsString()) as Json;
    if (data['schema'] != 1) {
      throw const FormatException('Unknown journal version');
    }
    final items = (data['sessions'] as List)
        .cast<Json>()
        .map(Workout.fromJson)
        .toList();
    if (items.map((w) => w.id).toSet().length != items.length) {
      throw const FormatException('Duplicate workout');
    }
    return items;
  }

  @override
  Future<void> write(List<Workout> items) async {
    final target = await _file();
    final pending = File('${target.path}.tmp');
    await pending.writeAsString(
      jsonEncode({'schema': 1, 'sessions': items}),
      flush: true,
    );
    await pending.rename(target.path);
  }
}

class JournalState {
  JournalState(Iterable<Workout> entries, {this.demo = false})
    : items = List.unmodifiable(sorted(entries));
  final List<Workout> items;
  final bool demo;
}

class Journal extends Cubit<JournalState> {
  Journal(this.store, List<Workout> initial) : super(JournalState(initial));
  final JournalStore store;
  JournalState? _personal;
  bool _writing = false;

  void demo(DateTime today) {
    if (state.demo || _writing) return;
    _personal = state;
    emit(JournalState(samples(today), demo: true));
  }

  void exitDemo() {
    if (_personal == null || _writing) return;
    emit(_personal!);
    _personal = null;
  }

  Future<void> save(Workout workout) =>
      _update([workout, ...state.items.where((w) => w.id != workout.id)]);
  Future<void> delete(String id) =>
      _update(state.items.where((w) => w.id != id));

  Future<void> _update(Iterable<Workout> next) async {
    if (_writing) throw StateError('Запись уже идёт');
    _writing = true;
    try {
      final result = JournalState(next, demo: state.demo);
      if (!state.demo) await store.write(result.items);
      if (!isClosed) emit(result);
    } finally {
      _writing = false;
    }
  }
}

List<Workout> samples(DateTime today) {
  final sessions = <Workout>[];
  const loads = [60, 65, 65, 70, 67, 72, 75, 80];
  for (var i = 0; i < loads.length; i++) {
    final date = shift(today, (i - loads.length + 1) * 4);
    sessions.add(
      Workout('bench$i', date, 'Грудь и плечи', [
        Lift('Жим лёжа', (loads[i] - 10) * 1000, 10),
        Lift('Жим лёжа', loads[i] * 1000, 8),
        Lift('Жим лёжа', loads[i] * 1000, 6),
        for (var j = 0; j < 3; j++) Lift('Жим гантелей', (14 + i) * 1000, 10),
        for (var j = 0; j < 3; j++)
          Lift('Махи в стороны', (6 + i ~/ 2) * 1000, 12),
      ]),
    );
    sessions.add(
      Workout('squat$i', shift(date, -2), 'Ноги и спина', [
        for (var j = 0; j < 4; j++) Lift('Приседания', (75 + i * 5) * 1000, 8),
        for (var j = 0; j < 3; j++)
          Lift('Тяга верхнего блока', (40 + i * 2) * 1000, 10),
      ]),
    );
  }
  return sessions;
}
