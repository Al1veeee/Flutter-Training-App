import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:repnote/main.dart';
import 'package:repnote/journal.dart';
import 'package:repnote/ui.dart';

import 'app_test.dart';

Future<void> icon(String path, int size) async {
  final r = ui.PictureRecorder();
  final canvas = Canvas(r);
  canvas.scale(size / 100.0);
  canvas.drawColor(ink, BlendMode.src);
  canvas.translate(50, 50);
  canvas.rotate(.31);
  for (final (i, h) in [30.0, 56.0, 40.0].indexed) {
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset((i - 1) * 18.0, 0),
          width: 12,
          height: h,
        ),
        const Radius.circular(4),
      ),
      Paint()..color = lime,
    );
  }
  final img = await r.endRecording().toImage(size, size);
  final data = await img.toByteData(format: ui.ImageByteFormat.png);
  await File(path).writeAsBytes(data!.buffer.asUint8List());
  img.dispose();
}

void main() {
  testWidgets('render portfolio screens', (t) async {
    await t.runAsync(() async {
      for (final e in {
        'mdpi': 48,
        'hdpi': 72,
        'xhdpi': 96,
        'xxhdpi': 144,
        'xxxhdpi': 192,
      }.entries) {
        await icon(
          'android/app/src/main/res/mipmap-${e.key}/ic_launcher.png',
          e.value,
        );
      }
      for (final file in Directory(
        'ios/Runner/Assets.xcassets/AppIcon.appiconset',
      ).listSync()) {
        final match = RegExp(r'Icon-App-([0-9.]+)x[0-9.]+@(\d)x.png')
            .firstMatch(file.path);
        if (match != null) {
          await icon(
            file.path,
            (double.parse(match[1]!) * int.parse(match[2]!)).round(),
          );
        }
      }
      final sdk = Platform.environment['FLUTTER_ROOT']!;
      final fontLoader = FontLoader('Roboto');
      for (final w in ['regular', 'medium', 'bold', 'black']) {
        final bytes = await File(
          '$sdk/bin/cache/artifacts/material_fonts/roboto-$w.ttf',
        ).readAsBytes();
        fontLoader.addFont(Future.value(ByteData.view(bytes.buffer)));
      }
      await fontLoader.load();
      final icons = FontLoader('MaterialIcons');
      final bytes = await File(
        '$sdk/bin/cache/artifacts/material_fonts/materialicons-regular.otf',
      ).readAsBytes();
      icons.addFont(Future.value(ByteData.view(bytes.buffer)));
      await icons.load();
    });
    final key = GlobalKey();
    final now = DateTime(2026, 12, 26);
    final store = MemoryStore()..sessions = samples(now);
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(390, 844);
    addTearDown(t.view.reset);
    await t.pumpWidget(
      RepaintBoundary(
        key: key,
        child: Repnote(store: store, today: now),
      ),
    );
    await t.pumpAndSettle();
    Future<void> snap(String name) async {
      await t.pumpAndSettle();
      final obj =
          key.currentContext!.findRenderObject() as RenderRepaintBoundary;
      await t.runAsync(() async {
        final img = await obj.toImage(pixelRatio: 2);
        final data = await img.toByteData(format: ui.ImageByteFormat.png);
        Directory('docs').createSync();
        File('docs/$name.png').writeAsBytesSync(data!.buffer.asUint8List());
        img.dispose();
      });
    }

    await snap('journal');
    await t.tap(find.text('Прогресс'));
    await snap('progress');
    await t.tap(find.text('Журнал'));
    await t.pumpAndSettle();
    await t.tap(find.text('Грудь и плечи').first);
    await snap('session');
  });
}
