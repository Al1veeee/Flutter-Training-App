import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:repnote/domain.dart';
import 'package:repnote/journal.dart';
import 'package:repnote/main.dart';

class MemoryStore implements JournalStore {
  List<Workout> sessions = [];
  @override
  Future<List<Workout>> read() async => sessions;
  @override
  Future<void> write(List<Workout> items) async {
    sessions = items;
  }
}

void main() {
  final today = DateTime(2026, 12, 25);
  late MemoryStore store;
  Future<void> start(WidgetTester t, {double width = 390}) async {
    store = MemoryStore();
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = Size(width, 820);
    addTearDown(t.view.reset);
    await t.pumpWidget(Repnote(store: store, today: today));
    await t.pumpAndSettle();
  }

  Future<void> tap(WidgetTester t, String label) async {
    await t.tap(find.text(label).first);
    await t.pumpAndSettle();
  }

  testWidgets('Write two sets, check volume, repeat and inspect progress', (
    t,
  ) async {
    await start(t);
    await tap(t, 'Записать тренировку');
    await tap(t, 'Добавить упражнение');
    await tap(t, 'Жим лёжа');
    await tap(t, 'Сохранить');
    expect(store.sessions, isEmpty);
    await t.enterText(find.byType(TextFormField).at(1), '62,5');
    await t.enterText(find.byType(TextFormField).at(2), '6');
    await tap(t, 'Подход');
    await tap(t, 'Сохранить');
    expect(store.sessions.single.volume, 750000);
    await tap(t, 'Повторить');
    await tap(t, 'Сохранить');
    expect(store.sessions.length, 2);
    await tap(t, 'Прогресс');
    expect(find.text('Рекорд за всё время'), findsOneWidget);
    await tap(t, 'Объём');
    expect(find.text('750 кг'), findsWidgets);
  });
  testWidgets('Small phones can open demo, search, edit and leave it', (
    t,
  ) async {
    await start(t, width: 320);
    await tap(t, 'Посмотреть пример');
    await tap(t, 'Прогресс');
    await tap(t, 'Объём');
    await tap(t, 'Журнал');
    await t.tap(find.byTooltip('Поиск'));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField), 'тяга');
    await t.pumpAndSettle();
    await tap(t, 'Ноги и спина');
    await t.tap(find.byTooltip('Удалить тренировку'));
    await t.pumpAndSettle();
    await tap(t, 'Удалить');
    await tap(t, 'Демо');
    expect(find.text('Первая тренировка'), findsOneWidget);
    expect(store.sessions, isEmpty);
  });

  testWidgets(
    'Custom exercise, discard changes, edit and delete last workout',
    (t) async {
      await start(t);
      await tap(t, 'Записать тренировку');
      await tap(t, 'Добавить упражнение');
      await t.enterText(find.byType(TextField).last, 'Жим в тренажёре');
      await t.pumpAndSettle();
      await tap(t, 'Добавить «Жим в тренажёре»');
      await t.enterText(find.byType(TextFormField).at(1), '25.25');
      await t.enterText(find.byType(TextFormField).at(2), '0x2');
      await tap(t, 'Сохранить');
      expect(store.sessions, isEmpty);
      await t.enterText(find.byType(TextFormField).at(2), '10');
      await tap(t, 'Сохранить');
      expect(store.sessions.single.title, 'Жим в тренажёре');
      await tap(t, 'Жим в тренажёре');
      await t.enterText(find.byType(TextFormField).at(2), '12');
      await t.tap(find.byTooltip('Назад'));
      await t.pumpAndSettle();
      await tap(t, 'Закрыть');
      expect(store.sessions.single.volume, 252500);
      await tap(t, 'Жим в тренажёре');
      await t.enterText(find.byType(TextFormField).at(2), '12');
      await tap(t, 'Сохранить');
      expect(store.sessions.single.volume, 303000);
      await tap(t, 'Жим в тренажёре');
      await t.tap(find.byTooltip('Удалить тренировку'));
      await t.pumpAndSettle();
      await tap(t, 'Удалить');
      expect(find.text('Первая тренировка'), findsOneWidget);
      expect(store.sessions, isEmpty);
    },
  );
}
