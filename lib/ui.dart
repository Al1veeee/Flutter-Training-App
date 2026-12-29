import 'package:flutter/material.dart';

import 'domain.dart';

const ink = Color(0xff101416);
const panel = Color(0xff1d2326);
const raised = Color(0xff2a3235);
const muted = Color(0xffafbbbf);
const lime = Color(0xffc2fa68);
const blue = Color(0xff92ccff);
const danger = Color(0xffff9a92);
const inset = EdgeInsets.fromLTRB(20, 12, 20, 28);
const months = [
  'янв',
  'фев',
  'мар',
  'апр',
  'мая',
  'июн',
  'июл',
  'авг',
  'сен',
  'окт',
  'ноя',
  'дек',
];
String stamp(DateTime d, {bool year = false}) =>
    '${d.day} ${months[d.month - 1]}${year ? ' ${d.year}' : ''}';
String amount(int grams) {
  final parts = kg(grams).split(',');
  parts[0] = parts.first.replaceAllMapped(
    RegExp(r'(\d)(?=(\d{3})+$)'),
    (m) => '${m[1]} ',
  );
  return parts.join(',');
}

String plural(int n, String one, String few, String many) =>
    n % 100 >= 11 && n % 100 <= 14
    ? many
    : switch (n % 10) {
        1 => one,
        2 || 3 || 4 => few,
        _ => many,
      };
String setsCount(int n) => '$n ${plural(n, 'подход', 'подхода', 'подходов')}';

TextStyle font(
  double size, [
  Color? color,
  FontWeight weight = FontWeight.w600,
]) => TextStyle(
  fontSize: size,
  color: color,
  fontWeight: weight,
  letterSpacing: size >= 26 ? -1.1 : 0,
);
BoxDecoration box([Color color = panel, double radius = 22]) =>
    BoxDecoration(color: color, borderRadius: BorderRadius.circular(radius));
Widget gap(double length) => SizedBox(width: length, height: length);

final appTheme = ThemeData(
  brightness: Brightness.dark,
  scaffoldBackgroundColor: ink,
  colorScheme: ColorScheme.fromSeed(
    seedColor: lime,
    brightness: Brightness.dark,
    primary: lime,
    onPrimary: ink,
    surface: panel,
    error: danger,
  ),
  appBarTheme: const AppBarTheme(
    backgroundColor: ink,
    surfaceTintColor: Colors.transparent,
    centerTitle: false,
    titleSpacing: 4,
  ),
  dividerColor: raised,
  inputDecorationTheme: InputDecorationTheme(
    filled: true,
    fillColor: raised,
    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: BorderSide.none,
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: const BorderSide(color: lime),
    ),
  ),
  filledButtonTheme: FilledButtonThemeData(
    style: FilledButton.styleFrom(
      backgroundColor: lime,
      foregroundColor: ink,
      minimumSize: const Size(0, 52),
      textStyle: font(16, ink, FontWeight.w700).copyWith(fontFamily: 'Roboto'),
    ),
  ),
);

class Mark extends StatelessWidget {
  const Mark({super.key});
  @override
  Widget build(BuildContext context) => Transform.rotate(
    angle: 0.31,
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final h in [14.0, 28.0, 20.0])
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 1.6),
            height: h,
            width: 6,
            decoration: box(lime, 2),
          ),
      ],
    ),
  );
}

class Content extends StatelessWidget {
  const Content(this.child, {super.key});
  final Widget child;
  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.topCenter,
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 620),
      child: child,
    ),
  );
}

Future<bool> confirm(BuildContext context, String title, String action) async =>
    await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title, style: font(20)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Отмена'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(action, style: font(15, danger)),
          ),
        ],
      ),
    ) ??
    false;

void notice(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(behavior: SnackBarBehavior.floating, content: Text(message)),
    );
}
