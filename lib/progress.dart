import 'dart:math';

import 'package:flutter/material.dart';

import 'domain.dart';
import 'editor.dart';
import 'ui.dart';

class ProgressPage extends StatefulWidget {
  const ProgressPage(this.items, this.today, {super.key});
  final List<Workout> items;
  final DateTime today;
  @override
  State<ProgressPage> createState() => _ProgressPageState();
}

class _ProgressPageState extends State<ProgressPage> {
  String? exercise;
  bool volume = false;
  int? selected;
  @override
  void didUpdateWidget(ProgressPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.items != oldWidget.items) selected = null;
  }

  @override
  Widget build(BuildContext context) {
    final names = <String, String>{};
    for (final item in widget.items) {
      for (final lift in item.sets) {
        names.putIfAbsent(lift.key, () => lift.name);
      }
    }
    final key = names.containsKey(exercise) ? exercise! : names.keys.first;
    final sessions = progress(widget.items, key);
    int metric(SessionStats s) => volume ? s.volume : s.peak;
    final last = sessions.skip(max(0, sessions.length - 12)).toList();
    final index = selected ?? last.length - 1;
    final values = last.map(metric).toList();
    final diff = values[index] - values.first;
    final best = sessions.map(metric).reduce(max);
    return ListView.builder(
      padding: inset,
      itemCount: sessions.length + 1,
      itemBuilder: (context, i) {
        if (i != 0) {
          final s = sessions[sessions.length - i];
          return ListTile(
            contentPadding: EdgeInsets.zero,
            onTap: () => openEditor(context, widget.today, workout: s.workout),
            title: Text(stamp(s.workout.date, year: true), style: font(16)),
            subtitle: Text(setsCount(s.count), style: font(13, muted)),
            trailing: Text(
              '${amount(metric(s))} кг',
              style: font(17, metric(s) == best ? lime : null),
            ),
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Прогресс', style: font(30)),
            gap(16),
            DropdownButtonFormField<String>(
              key: ValueKey(key),
              initialValue: key,
              isExpanded: true,
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.fitness_center_rounded, color: lime),
              ),
              items: [
                for (final name in names.entries)
                  DropdownMenuItem(
                    value: name.key,
                    child: Text(name.value, overflow: TextOverflow.ellipsis),
                  ),
              ],
              onChanged: (v) => setState(() {
                exercise = v;
                selected = null;
              }),
            ),
            gap(14),
            Container(
              decoration: box(raised, 16),
              padding: const EdgeInsets.all(4),
              child: Row(
                children: [
                  for (final v in [false, true])
                    Expanded(
                      child: Semantics(
                        selected: volume == v,
                        button: true,
                        child: GestureDetector(
                          onTap: () => setState(() => volume = v),
                          child: Container(
                            alignment: Alignment.center,
                            padding: const EdgeInsets.symmetric(vertical: 11),
                            decoration: box(volume == v ? lime : raised, 12),
                            child: Text(
                              v ? 'Объём' : 'Макс. вес',
                              style: font(15, volume == v ? ink : muted),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            gap(14),
            Container(
              decoration: box(),
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    stamp(last[index].workout.date, year: true),
                    style: font(14, muted),
                  ),
                  Row(
                    children: [
                      Expanded(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text(
                            '${amount(values[index])} кг',
                            style: font(36),
                          ),
                        ),
                      ),
                      if (index > 0)
                        Flexible(
                          child: Text(
                            '${diff > 0 ? '+' : ''}${amount(diff)} кг',
                            style: font(17, diff < 0 ? danger : lime),
                          ),
                        ),
                    ],
                  ),
                  if (index > 0)
                    Text(
                      'по сравнению с ${stamp(last.first.workout.date)}',
                      style: font(13, muted),
                    ),
                  gap(18),
                  if (values.length == 1)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      child: Text(
                        'После второй тренировки здесь появится график.',
                        style: font(15, muted),
                      ),
                    )
                  else ...[
                    LayoutBuilder(
                      builder: (context, constraints) {
                        void pick(Offset offset) {
                          final fraction =
                              ((offset.dx - 7) / (constraints.maxWidth - 14))
                                  .clamp(0, 1);
                          setState(
                            () => selected = (fraction * (values.length - 1))
                                .round(),
                          );
                        }

                        return Semantics(
                          label: 'График последних тренировок в килограммах',
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTapUp: (d) => pick(d.localPosition),
                            onHorizontalDragUpdate: (d) =>
                                pick(d.localPosition),
                            child: CustomPaint(
                              size: Size(constraints.maxWidth, 132),
                              painter: _Plot(values, index),
                            ),
                          ),
                        );
                      },
                    ),
                    gap(7),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          stamp(last.first.workout.date),
                          style: font(12, muted),
                        ),
                        Text(
                          stamp(last.last.workout.date),
                          style: font(12, muted),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            gap(15),
            Row(
              children: [
                const Icon(Icons.emoji_events_outlined, color: lime),
                gap(8),
                Expanded(child: Text('Рекорд за всё время', style: font(15))),
                Flexible(
                  child: Text(
                    '${amount(best)} кг',
                    textAlign: TextAlign.end,
                    style: font(18, lime),
                  ),
                ),
              ],
            ),
            gap(20),
            Text('История', style: font(22)),
          ],
        );
      },
    );
  }
}

class _Plot extends CustomPainter {
  _Plot(this.values, this.index);
  final List<int> values;
  final int index;

  @override
  void paint(Canvas canvas, Size size) {
    final low = values.reduce(min), high = values.reduce(max);
    final points = [
      for (final (i, value) in values.indexed)
        Offset(
          7 + i * (size.width - 14) / (values.length - 1),
          low == high
              ? size.height / 2
              : 10 + (high - value) / (high - low) * (size.height - 28),
        ),
    ];
    final grid = Paint()
      ..color = raised
      ..strokeWidth = 1;
    for (int i = 0; i < 4; i++) {
      final y = 10 + (size.height - 28) * i / 3;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
    }
    final line = Path()..addPolygon(points, false);
    final area = Path.from(line)
      ..lineTo(points.last.dx, size.height)
      ..lineTo(points.first.dx, size.height)
      ..close();
    canvas.drawPath(
      area,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [lime.withValues(alpha: .28), lime.withValues(alpha: 0)],
        ).createShader(Offset.zero & size),
    );
    canvas.drawPath(
      line,
      Paint()
        ..color = lime
        ..style = PaintingStyle.stroke
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = 3,
    );
    for (final (i, p) in points.indexed) {
      canvas.drawCircle(
        p,
        i == index ? 7 : 4,
        Paint()..color = i == index ? lime : panel,
      );
      canvas.drawCircle(
        p,
        i == index ? 3 : 4,
        Paint()
          ..color = i == index ? ink : lime
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
    }
  }

  @override
  bool shouldRepaint(_Plot old) => old.index != index || old.values != values;
}
