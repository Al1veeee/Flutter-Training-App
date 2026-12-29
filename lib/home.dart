import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'domain.dart';
import 'journal.dart';
import 'ui.dart';
import 'editor.dart';
import 'progress.dart';

class Home extends StatefulWidget {
  const Home({super.key, this.today});
  final DateTime? today;
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> with WidgetsBindingObserver {
  bool chart = false;
  DateTime get today => day(widget.today ?? DateTime.now());

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final journal = context.read<Journal>();
    final state = context.watch<Journal>().state;
    void toggle() {
      setState(() => chart = false);
      if (state.demo) {
        journal.exitDemo();
      } else {
        journal.demo(today);
        notice(context, 'Демо • Изменения не попадут в ваш журнал');
      }
    }

    Widget tab(bool value, IconData icon, String name) {
      final color = chart == value ? lime : muted;
      return Expanded(
        child: Semantics(
          selected: chart == value,
          button: true,
          child: InkWell(
            onTap: () => setState(() => chart = value),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                gap(10),
                Icon(icon, color: color),
                gap(3),
                Text(name, style: font(12, color)),
                gap(9),
              ],
            ),
          ),
        ),
      );
    }

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Content(
          Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(22, 12, 16, 6),
                child: Row(
                  children: [
                    const Mark(),
                    gap(10),
                    Expanded(
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            'Repnote',
                            style: font(25, null, FontWeight.w800),
                          ),
                        ),
                      ),
                    ),
                    if (state.demo)
                      Tooltip(
                        message: 'Выйти из демо',
                        child: TextButton.icon(
                          onPressed: toggle,
                          label: const Text('Демо'),
                          icon: const Icon(Icons.close_rounded, size: 17),
                        ),
                      )
                    else if (state.items.isNotEmpty)
                      IconButton(
                        tooltip: 'Открыть деморежим',
                        onPressed: toggle,
                        icon: const Icon(
                          Icons.play_circle_outline_rounded,
                          color: muted,
                        ),
                      ),
                  ],
                ),
              ),
              Expanded(
                child: state.items.isEmpty
                    ? _Empty(
                        onDemo: state.demo ? null : toggle,
                        today: today,
                        chart: chart,
                      )
                    : chart
                    ? ProgressPage(state.items, today)
                    : Diary(state.items, today),
              ),
            ],
          ),
        ),
      ),
      bottomNavigationBar: Material(
        color: panel,
        child: SafeArea(
          top: false,
          child: Row(
            children: [
              tab(false, Icons.calendar_view_day_rounded, 'Журнал'),
              IconButton.filled(
                onPressed: () => openEditor(context, today),
                tooltip: 'Новая тренировка',
                icon: const Icon(Icons.add_rounded, size: 31),
                style: IconButton.styleFrom(
                  backgroundColor: lime,
                  foregroundColor: ink,
                  minimumSize: const Size(68, 48),
                ),
              ),
              tab(true, Icons.show_chart_rounded, 'Прогресс'),
            ],
          ),
        ),
      ),
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty({
    required this.onDemo,
    required this.today,
    required this.chart,
  });
  final VoidCallback? onDemo;
  final DateTime today;
  final bool chart;

  @override
  Widget build(BuildContext context) => Center(
    child: SingleChildScrollView(
      padding: inset,
      child: Column(
        children: [
          Container(
            width: 100,
            height: 100,
            decoration: box(lime, 34),
            child: Transform.rotate(
              angle: -.35,
              child: Icon(
                chart
                    ? Icons.trending_up_rounded
                    : Icons.fitness_center_rounded,
                size: 54,
                color: ink,
              ),
            ),
          ),
          gap(27),
          Text(
            chart ? 'Здесь будет график' : 'Первая тренировка',
            style: font(28),
            textAlign: TextAlign.center,
          ),
          gap(12),
          Text(
            chart ? 'Запишите подходы, чтобы увидеть динамику веса и объёма.' : 'Добавьте упражнение, вес и повторы.\nRepnote посчитает объём за вас.',
            textAlign: TextAlign.center,
            style: font(16, muted, FontWeight.w400),
          ),
          gap(27),
          FilledButton.icon(
            onPressed: () => openEditor(context, today),
            icon: const Icon(Icons.add),
            label: const Text('Записать тренировку'),
          ),
          if (onDemo != null) ...[
            gap(8),
            TextButton(
              onPressed: onDemo,
              child: const Text('Посмотреть пример'),
            ),
          ],
        ],
      ),
    ),
  );
}

class Diary extends StatefulWidget {
  const Diary(this.items, this.today, {super.key});
  final List<Workout> items;
  final DateTime today;
  @override
  State<Diary> createState() => _DiaryState();
}

class _DiaryState extends State<Diary> {
  bool search = false;
  String query = '';
  @override
  Widget build(BuildContext context) {
    final records = widget.items
        .where(
          (w) =>
              w.title.toLowerCase().contains(query) ||
              w.sets.any((s) => s.key.contains(query)),
        )
        .toList();
    return ListView.builder(
      padding: inset,
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      itemCount: records.length + 1,
      itemBuilder: (context, index) {
        if (index == 0) {
          return Column(
            children: [
              if (!search) _Week(widget.items, widget.today),
              gap(12),
              Row(
                children: [
                  Expanded(
                    child: search
                        ? TextField(
                            autofocus: true,
                            decoration: const InputDecoration(
                              hintText: 'Название или упражнение',
                            ),
                            onChanged: (v) =>
                                setState(() => query = clean(v).toLowerCase()),
                          )
                        : Text('Тренировки', style: font(23)),
                  ),
                  IconButton(
                    tooltip: search ? 'Закрыть поиск' : 'Поиск',
                    icon: Icon(search ? Icons.close : Icons.search_rounded),
                    onPressed: () => setState(() {
                      search = !search;
                      query = '';
                    }),
                  ),
                ],
              ),
              gap(10),
              if (records.isEmpty) const Text('Совпадений нет'),
            ],
          );
        }
        final w = records[index - 1];
        return Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Material(
            color: panel,
            borderRadius: BorderRadius.circular(20),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () => openEditor(context, widget.today, workout: w),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(17, 14, 10, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          w.date == widget.today
                              ? 'Сегодня'
                              : stamp(
                                  w.date,
                                  year: w.date.year != widget.today.year,
                                ),
                          style: font(13, muted),
                        ),
                        const Spacer(),
                        Text('${amount(w.volume)} кг', style: font(15, lime)),
                        gap(8),
                      ],
                    ),
                    gap(3),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            w.title,
                            style: font(20),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const Icon(Icons.chevron_right_rounded, color: muted),
                      ],
                    ),
                    gap(7),
                    Text(
                      w.groups.values.map((g) => g.first.name).join('  ·  '),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: font(14, muted, FontWeight.w400),
                    ),
                    gap(10),
                    const Divider(height: 1, color: raised),
                    gap(4),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            setsCount(w.sets.length),
                            style: font(14, muted),
                          ),
                        ),
                        TextButton.icon(
                          onPressed: () => openEditor(
                            context,
                            widget.today,
                            workout: w,
                            repeat: true,
                          ),
                          icon: const Icon(Icons.replay_rounded, size: 18),
                          label: const Text('Повторить'),
                          style: TextButton.styleFrom(foregroundColor: blue),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _Week extends StatelessWidget {
  const _Week(this.items, this.today);
  final List<Workout> items;
  final DateTime today;
  @override
  Widget build(BuildContext context) {
    final values = weekVolumes(items, today);
    final peak = max(1, values.reduce(max));
    final monday = shift(today, 1 - today.weekday);
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: box(lime, 26),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text('Объём за неделю', style: font(15, ink))),
              Text(
                '${stamp(monday)} – ${stamp(shift(monday, 6))}',
                style: font(12, ink),
              ),
            ],
          ),
          gap(4),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              '${amount(values.fold<int>(0, (a, b) => a + b))} кг',
              style: font(41, ink, FontWeight.w800),
            ),
          ),
          gap(15),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (var i = 0; i < 7; i++)
                Expanded(
                  child: Semantics(
                    label: '${stamp(shift(monday, i))}, ${kg(values[i])} кг',
                    child: Column(
                      children: [
                        Tooltip(
                          message: '${amount(values[i])} кг',
                          child: Container(
                            height: 6 + values[i] / peak * 49,
                            width: 23,
                            decoration: box(
                              values[i] == 0 ? ink.withValues(alpha: .14) : ink,
                              7,
                            ),
                          ),
                        ),
                        gap(7),
                        Text(
                          ['Пн', 'Вт', 'Ср', 'Чт', 'Пт', 'Сб', 'Вс'][i],
                          style: font(
                            13,
                            ink,
                            today.weekday == i + 1
                                ? FontWeight.w900
                                : FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
