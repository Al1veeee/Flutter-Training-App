import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'domain.dart';
import 'journal.dart';
import 'ui.dart';

Future<void> openEditor(
  BuildContext context,
  DateTime today, {
  Workout? workout,
  bool repeat = false,
}) async {
  final journal = context.read<Journal>();
  await Navigator.push(
    context,
    MaterialPageRoute<void>(
      builder: (_) => BlocProvider.value(
        value: journal,
        child: Editor(today, workout, repeat),
      ),
    ),
  );
}

// Plain form values survive list recycling. A stable key keeps focus on its row.
class _Row {
  _Row([this.weight = '', this.reps = '']);
  String weight;
  String reps;
  _Row copy() => _Row(weight, reps);
  int? get repeats {
    final text = reps.trim();
    if (!RegExp(r'^\d{1,3}$').hasMatch(text)) return null;
    final value = int.parse(text);
    return value == 0 ? null : value;
  }

  Lift? lift(String name) {
    final g = parseGrams(weight);
    final r = repeats;
    return g == null || r == null ? null : Lift(name, g, r);
  }
}

class _Group {
  _Group(this.name, this.rows);
  final String name;
  final List<_Row> rows;
}

class Editor extends StatefulWidget {
  const Editor(this.today, this.original, this.repeat, {super.key});
  final DateTime today;
  final Workout? original;
  final bool repeat;
  @override
  State<Editor> createState() => _EditorState();
}

class _EditorState extends State<Editor> {
  late final groups = [
    for (final sets in widget.original?.groups.values ?? <List<Lift>>[])
      _Group(sets.first.name, [
        for (final s in sets) _Row(kg(s.grams), '${s.reps}'),
      ]),
  ];
  late String title = widget.original?.title ?? '';
  bool get editing => widget.original != null && !widget.repeat;
  late DateTime date = editing ? widget.original!.date : widget.today;
  bool dirty = false, busy = false, validate = false;
  final scroll = ScrollController();
  List<Lift> get valid => [
    for (final group in groups)
      for (final row in group.rows) ?row.lift(group.name),
  ];

  @override
  void dispose() {
    scroll.dispose();
    super.dispose();
  }

  void change(VoidCallback update) {
    if (!busy) {
      setState(() {
        update();
        dirty = true;
      });
    }
  }

  Future<void> close() async {
    if (busy) return;
    if (!dirty ||
        await confirm(context, 'Закрыть без сохранения?', 'Закрыть')) {
      if (mounted) Navigator.pop(context);
    }
  }

  Future<void> persist({bool delete = false}) async {
    if (busy) return;
    final journal = context.read<Journal>();
    final sets = valid;
    if (delete) {
      if (!await confirm(context, 'Удалить тренировку?', 'Удалить') ||
          !mounted) {
        return;
      }
    } else if (groups.isEmpty ||
        sets.length != groups.fold<int>(0, (n, g) => n + g.rows.length)) {
      setState(() => validate = true);
      return;
    }
    setState(() => busy = true);
    try {
      if (delete) {
        await journal.delete(widget.original!.id);
      } else {
        final id = editing
            ? widget.original!.id
            : DateTime.now().microsecondsSinceEpoch.toString();
        await journal.save(
          Workout(
            id,
            date,
            clean(title).isEmpty ? groups.first.name : title,
            sets,
          ),
        );
      }
      if (mounted) Navigator.pop(context);
    } catch (_) {
      if (!mounted) return;
      setState(() => busy = false);
      notice(context, 'Не удалось записать изменения. Попробуйте ещё раз.');
    }
  }

  Future<void> choose() async {
    final names = <String, String>{};
    for (final item in context.read<Journal>().state.items) {
      for (final s in item.sets) {
        names.putIfAbsent(s.key, () => s.name);
      }
    }
    for (final name in [
      'Жим лёжа',
      'Приседания',
      'Становая тяга',
      'Жим гантелей',
      'Тяга верхнего блока',
      'Тяга штанги в наклоне',
      'Выпады',
      'Жим ногами',
      'Сгибание рук',
      'Махи в стороны',
    ]) {
      names.putIfAbsent(name.toLowerCase(), () => name);
    }
    final choice = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _Picker(names),
    );
    if (choice == null || !mounted) return;
    final existing = groups
        .where((g) => g.name.toLowerCase() == choice.toLowerCase())
        .firstOrNull;
    if (existing != null) {
      notice(context, 'Это упражнение уже есть. Добавьте к нему подход.');
      return;
    }
    change(() => groups.add(_Group(choice, [_Row()])));
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (scroll.hasClients) {
        scroll.animateTo(
          scroll.position.maxScrollExtent,
          duration: const Duration(milliseconds: 260),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> pickDate() async {
    final value = await showDatePicker(
      context: context,
      initialDate: date,
      firstDate: DateTime(1970),
      lastDate: date.isAfter(widget.today) ? date : widget.today,
    );
    if (value != null && mounted) change(() => date = value);
  }

  Widget exercise(_Group group) {
    final previous = context
        .read<Journal>()
        .state
        .items
        .where(
          (w) =>
              (!editing || w.id != widget.original?.id) &&
              !w.date.isAfter(date) &&
              w.groups.containsKey(group.name.toLowerCase()),
        )
        .firstOrNull;
    final history = previous?.groups[group.name.toLowerCase()];
    return Container(
      key: ObjectKey(group),
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.fromLTRB(14, 8, 8, 6),
      decoration: box(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(group.name, style: font(19))),
              IconButton(
                onPressed: () async {
                  if (group.rows.any(
                        (r) => r.weight.isNotEmpty || r.reps.isNotEmpty,
                      ) &&
                      !await confirm(
                        context,
                        'Убрать упражнение и его подходы?',
                        'Убрать',
                      )) {
                    return;
                  }
                  if (mounted) change(() => groups.remove(group));
                },
                tooltip: 'Убрать упражнение',
                icon: const Icon(Icons.close_rounded, color: muted, size: 20),
              ),
            ],
          ),
          if (history != null) ...[
            Text(
              '${stamp(previous!.date)}  ·  ${history.map((s) => '${kg(s.grams)} × ${s.reps}').join('   ')}',
              style: font(13, blue),
            ),
            gap(14),
          ],
          Row(
            children: [
              SizedBox(width: 32, child: Text('№', style: font(13, muted))),
              Expanded(child: Text('Вес, кг', style: font(13, muted))),
              gap(10),
              Expanded(child: Text('Повторы', style: font(13, muted))),
              gap(44),
            ],
          ),
          for (final (index, row) in group.rows.indexed)
            Padding(
              key: ObjectKey(row),
              padding: const EdgeInsets.only(top: 9),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  SizedBox(
                    width: 32,
                    child: Text('${index + 1}', style: font(15)),
                  ),
                  Expanded(
                    child: TextFormField(
                      initialValue: row.weight,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: InputDecoration(
                        hintText: 'кг',
                        errorText: validate && parseGrams(row.weight) == null
                            ? 'Проверьте'
                            : null,
                      ),
                      onChanged: (v) => change(() => row.weight = v),
                    ),
                  ),
                  gap(10),
                  Expanded(
                    child: TextFormField(
                      initialValue: row.reps,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        hintText: 'раз',
                        errorText: validate && row.repeats == null
                            ? '1–999'
                            : null,
                      ),
                      onChanged: (v) => change(() => row.reps = v),
                    ),
                  ),
                  SizedBox(
                    width: 44,
                    child: IconButton(
                      tooltip: 'Убрать подход',
                      onPressed: group.rows.length == 1
                          ? null
                          : () => change(() => group.rows.remove(row)),
                      icon: const Icon(
                        Icons.remove_circle_outline_rounded,
                        size: 20,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          TextButton.icon(
            onPressed: () =>
                change(() => group.rows.add(group.rows.last.copy())),
            icon: const Icon(Icons.add, size: 19),
            label: const Text('Подход'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final sets = valid;
    final volume = sets.fold<int>(0, (sum, s) => sum + s.volume);
    return PopScope(
      canPop: !dirty && !busy,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) close();
      },
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(
            onPressed: close,
            tooltip: 'Назад',
            icon: const Icon(Icons.arrow_back_rounded),
          ),
          title: Text(
            editing
                ? 'Тренировка'
                : widget.repeat
                ? 'Повтор тренировки'
                : 'Новая тренировка',
            style: font(19),
          ),
          actions: [
            if (editing)
              IconButton(
                tooltip: 'Удалить тренировку',
                onPressed: busy ? null : () => persist(delete: true),
                icon: const Icon(Icons.delete_outline_rounded, color: danger),
              ),
          ],
        ),
        body: AbsorbPointer(
          absorbing: busy,
          child: Content(
            Column(
              children: [
                Expanded(
                  child: ListView(
                    controller: scroll,
                    padding: inset,
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.onDrag,
                    children: [
                      if (context.read<Journal>().state.demo)
                        Text(
                          'Деморежим • Без записи в личный журнал',
                          style: font(13, blue),
                        ),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: TextButton.icon(
                          onPressed: pickDate,
                          icon: const Icon(
                            Icons.calendar_today_outlined,
                            size: 18,
                          ),
                          label: Text(stamp(date, year: true)),
                        ),
                      ),
                      TextFormField(
                        initialValue: title,
                        textCapitalization: TextCapitalization.sentences,
                        decoration: const InputDecoration(
                          hintText: 'Название (необязательно)',
                        ),
                        onChanged: (value) => change(() => title = value),
                      ),
                      gap(20),
                      ...groups.map(exercise),
                      if (validate && groups.isEmpty)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Text(
                            'Добавьте хотя бы одно упражнение',
                            style: font(14, danger),
                          ),
                        ),
                      OutlinedButton.icon(
                        onPressed: choose,
                        icon: const Icon(Icons.add),
                        label: const Text('Добавить упражнение'),
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(0, 51),
                          side: const BorderSide(color: lime),
                        ),
                      ),
                    ],
                  ),
                ),
                SafeArea(
                  top: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 10, 20, 13),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                setsCount(sets.length),
                                style: font(13, muted),
                              ),
                              FittedBox(
                                child: Text(
                                  '${amount(volume)} кг',
                                  style: font(22),
                                ),
                              ),
                            ],
                          ),
                        ),
                        gap(9),
                        FilledButton(
                          onPressed: busy ? null : () => persist(),
                          child: Text(busy ? 'Запись…' : 'Сохранить'),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Picker extends StatefulWidget {
  const _Picker(this.names);
  final Map<String, String> names;
  @override
  State<_Picker> createState() => _PickerState();
}

class _PickerState extends State<_Picker> {
  String query = '';
  @override
  Widget build(BuildContext context) {
    final key = query.toLowerCase();
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: FractionallySizedBox(
        heightFactor: .85,
        child: SafeArea(
          child: Padding(
            padding: inset,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                gap(10),
                Text('Упражнения', style: font(23)),
                gap(16),
                TextField(
                  decoration: const InputDecoration(
                    hintText: 'Найти или создать',
                    prefixIcon: Icon(Icons.search),
                  ),
                  onChanged: (v) => setState(() => query = clean(v)),
                  textCapitalization: TextCapitalization.sentences,
                ),
                gap(8),
                Expanded(
                  child: ListView(
                    children: [
                      if (key.isNotEmpty && !widget.names.containsKey(key))
                        ListTile(
                          leading: const Icon(Icons.add, color: lime),
                          title: Text(
                            'Добавить «$query»',
                            style: font(16, lime),
                          ),
                          onTap: () => Navigator.pop(context, query),
                        ),
                      for (final e in widget.names.entries)
                        if (e.key.contains(key))
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            title: Text(e.value),
                            trailing: const Icon(Icons.add_rounded),
                            onTap: () => Navigator.pop(context, e.value),
                          ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
