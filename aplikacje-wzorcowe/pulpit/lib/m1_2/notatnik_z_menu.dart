import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import '../m1_1/okno.dart' show oknoProvider;
import '../wspolne/aplikacja.dart';
import '../wspolne/motyw.dart';
import '../wspolne/wybor_jezyka.dart';
import 'menu.dart';
import 'notatnik.dart';
import 'ustawienia.dart';

void main() {
  runApp(
    const ProviderScope(child: AplikacjaNotatnika(ekran: EkranNotatnika())),
  );
}

/// Rama przykładów z językiem z providera (menu Widok go zmienia).
class AplikacjaNotatnika extends ConsumerWidget {
  const AplikacjaNotatnika({
    super.key,
    required this.ekran,
    this.zrodlo = kolorZrodlowy,
  });

  final Widget ekran;

  /// Kolor źródłowy motywu, np. akcent systemu (moduł 3.1).
  final Color zrodlo;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp(
      onGenerateTitle: (context) => context.l10n.tytulAplikacji,
      theme: motyw(Brightness.light, zrodlo: zrodlo),
      darkTheme: motyw(Brightness.dark, zrodlo: zrodlo),
      themeMode: trybMotywuUruchomienia(),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: ref.watch(jezykAplikacjiProvider),
      localeListResolutionCallback: wybierzJezyk,
      debugShowCheckedModeBanner: false,
      home: ekran,
    );
  }
}

class EkranNotatnika extends ConsumerStatefulWidget {
  const EkranNotatnika({super.key});

  @override
  ConsumerState<EkranNotatnika> createState() => _EkranNotatnikaState();
}

class _EkranNotatnikaState extends ConsumerState<EkranNotatnika> {
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Tytuł okna z tłumaczeń, jak w module 1.1.
    ref.read(oknoProvider)?.title = context.l10n.tytulAplikacji;
  }

  @override
  Widget build(BuildContext context) {
    final stan = ref.watch(notatnikProvider);
    final biezaca = stan.biezaca;
    return Scaffold(
      body: MenuNotatnika(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (ref.watch(pokazListeProvider)) ...[
              const SizedBox(width: 240, child: ListaNotatek()),
              const VerticalDivider(width: 1),
            ],
            Expanded(
              child: biezaca == null
                  ? Center(child: Text(context.l10n.menuPusto))
                  : EdytorNotatki(
                      // Inna notatka: nowy edytor z jej tekstem.
                      key: ValueKey(biezaca.numer),
                      notatka: biezaca,
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Lista otwartych notatek; kropka oznacza niezapisane zmiany.
class ListaNotatek extends ConsumerWidget {
  const ListaNotatek({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stan = ref.watch(notatnikProvider);
    return ListView(
      children: [
        for (final (i, notatka) in stan.notatki.indexed)
          ListTile(
            title: Text(context.l10n.menuBezNazwy(notatka.numer)),
            trailing: notatka.niezapisana
                ? const Icon(Icons.circle, size: 10)
                : null,
            selected: i == stan.wybrana,
            onTap: () => ref.read(notatnikProvider.notifier).wybierz(i),
          ),
      ],
    );
  }
}

/// Pole tekstowe jednej notatki.
class EdytorNotatki extends ConsumerStatefulWidget {
  const EdytorNotatki({super.key, required this.notatka});

  final Notatka notatka;

  @override
  ConsumerState<EdytorNotatki> createState() => _EdytorNotatkiState();
}

class _EdytorNotatkiState extends ConsumerState<EdytorNotatki> {
  late final _tekst = TextEditingController(text: widget.notatka.tekst);

  @override
  void dispose() {
    _tekst.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: TextField(
        controller: _tekst,
        autofocus: true,
        expands: true,
        maxLines: null,
        textAlignVertical: TextAlignVertical.top,
        decoration: InputDecoration(
          border: const OutlineInputBorder(),
          hintText: context.l10n.menuPodpowiedz,
        ),
        onChanged: ref.read(notatnikProvider.notifier).zmienTekst,
      ),
    );
  }
}
