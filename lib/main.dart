import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'journal.dart';
import 'home.dart';
import 'ui.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(Repnote(store: FileStore.device()));
}

class Repnote extends StatefulWidget {
  const Repnote({super.key, required this.store, this.today});
  final JournalStore store;
  final DateTime? today;
  @override
  State<Repnote> createState() => _RepnoteState();
}

class _RepnoteState extends State<Repnote> {
  late var loading = widget.store.read();
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Repnote',
    debugShowCheckedModeBanner: false,
    theme: appTheme,
    locale: const Locale('ru'),
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    supportedLocales: const [Locale('ru')],
    home: FutureBuilder(
      future: loading,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        if (snapshot.hasError) {
          return Scaffold(
            body: Center(
              child: Padding(
                padding: inset,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('Не удалось открыть журнал', style: font(20)),
                    gap(8),
                    const Text('Данные на устройстве не изменены.'),
                    gap(16),
                    FilledButton(
                      onPressed: () =>
                          setState(() => loading = widget.store.read()),
                      child: const Text('Попробовать снова'),
                    ),
                  ],
                ),
              ),
            ),
          );
        }
        return BlocProvider(
          create: (_) => Journal(widget.store, snapshot.requireData),
          child: Home(today: widget.today),
        );
      },
    ),
  );
}
