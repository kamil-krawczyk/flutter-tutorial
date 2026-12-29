import 'dart:ui' show AppExitType;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../m1_1/okno.dart' show oknoProvider;
import '../m1_1/preferencje.dart';
import '../m1_2/menu.dart';
import '../m1_2/notatnik.dart';
import '../m1_2/notatnik_z_menu.dart';
import '../m1_2/ustawienia.dart';
import '../wspolne/aplikacja.dart';
import '../m1_3/skroty.dart';
import '../m1_4/podzial.dart';
import '../m1_4/powiekszenie.dart';
import '../m1_5/lista_przeciagana.dart';
import '../m1_5/upuszczanie.dart';
import 'ostatnie.dart';
import 'pliki_notatnika.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final preferencje = await SharedPreferencesWithCache.create(
    cacheOptions: const SharedPreferencesWithCacheOptions(
      allowList: {OstatnioOtwierane.klucz},
    ),
  );
  runApp(
    ProviderScope(
      overrides: [preferencjeProvider.overrideWithValue(preferencje)],
      child: const AplikacjaNotatnika(
        ekran: UpuszczaniePlikow(child: EkranPlikow()),
      ),
    ),
  );
}

/// Pytanie o zastąpienie istniejącego pliku (Zapisz jako… na Linuksie).
Future<bool> zapytajONadpisanie(BuildContext context, String nazwa) async {
  if (!context.mounted) return false;
  final l10n = context.l10n;
  final zastap = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      content: Text(l10n.plikiNadpisac(nazwa)),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: Text(l10n.anuluj),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context, true),
          child: Text(l10n.plikiZastap),
        ),
      ],
    ),
  );
  return zastap ?? false;
}

class OtworzIntent extends Intent {
  const OtworzIntent();
}

class ZapiszJakoIntent extends Intent {
  const ZapiszJakoIntent();
}

class EkranPlikow extends ConsumerStatefulWidget {
  const EkranPlikow({super.key});

  @override
  ConsumerState<EkranPlikow> createState() => _EkranPlikowState();
}

class _EkranPlikowState extends ConsumerState<EkranPlikow> {
  static const _domyslnaSzerokosc = 240.0;
  final _szukaj = TextEditingController();
  final _fokusSzukania = FocusNode(debugLabel: 'szukaj');
  final _fokusEdytora = FocusScopeNode(debugLabel: 'edytor');
  var _szerokoscListy = _domyslnaSzerokosc;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    ref.read(oknoProvider)?.title = context.l10n.tytulAplikacji;
  }

  @override
  void dispose() {
    _szukaj.dispose();
    _fokusSzukania.dispose();
    _fokusEdytora.dispose();
    super.dispose();
  }

  void _szukajNotatek() {
    ref.read(pokazListeProvider.notifier).ustaw(true);
    _fokusSzukania.requestFocus();
    _szukaj.selection = TextSelection(
      baseOffset: 0,
      extentOffset: _szukaj.text.length,
    );
  }

  /// Przeciąganie uchwytu: lista od 160 do 400 punktów szerokości.
  void _przesunPodzial(double dx) =>
      setState(() => _szerokoscListy = (_szerokoscListy + dx).clamp(160, 400));

  void _wrocDoEdytora() {
    _szukaj.clear();
    setState(() {});
    _fokusEdytora.requestFocus();
  }

  /// Wykonuje polecenie pliku; błąd pokazuje na dole okna.
  Future<void> _plik(
    Future<void> Function(PlikiNotatnika pliki) polecenie,
  ) async {
    try {
      await polecenie(ref.read(plikiNotatnikaProvider));
    } on BladPliku catch (blad) {
      if (!mounted) return;
      final komunikat = komunikatBledu(context.l10n, blad);
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(komunikat)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    Future<bool> czyNadpisac(String nazwa) =>
        zapytajONadpisanie(context, nazwa);
    final notatnik = ref.read(notatnikProvider.notifier);
    final stan = ref.watch(notatnikProvider);
    final biezaca = stan.biezaca;
    return Scaffold(
      body: Shortcuts(
        shortcuts: {
          ...skrotyNotatnika(),
          skrot(LogicalKeyboardKey.keyO): const OtworzIntent(),
          skrot(LogicalKeyboardKey.keyS, shift: true): const ZapiszJakoIntent(),
        },
        child: Actions(
          actions: {
            NowaNotatkaIntent: CallbackAction<NowaNotatkaIntent>(
              onInvoke: (_) => notatnik.nowa(),
            ),
            OtworzIntent: CallbackAction<OtworzIntent>(
              onInvoke: (_) => _plik((pliki) => pliki.otworz(l10n)),
            ),
            ZapiszIntent: CallbackAction<ZapiszIntent>(
              onInvoke: (_) =>
                  _plik((pliki) => pliki.zapisz(l10n, czyNadpisac)),
            ),
            ZapiszJakoIntent: CallbackAction<ZapiszJakoIntent>(
              onInvoke: (_) =>
                  _plik((pliki) => pliki.zapiszJako(l10n, czyNadpisac)),
            ),
            ZamknijNotatkeIntent: CallbackAction<ZamknijNotatkeIntent>(
              onInvoke: (_) => notatnik.zamknij(),
            ),
            ZakonczIntent: CallbackAction<ZakonczIntent>(
              onInvoke: (_) => ServicesBinding.instance.exitApplication(
                AppExitType.cancelable,
              ),
            ),
            SzukajIntent: CallbackAction<SzukajIntent>(
              onInvoke: (_) => _szukajNotatek(),
            ),
          },
          // Pole tekstowe, które traci fokus, oddaje go najbliższemu
          // FocusScope. Ten leży pod Shortcuts, więc skróty dalej działają.
          child: FocusScope(
            autofocus: true,
            child: MenuNotatnika(
              szukaj: _szukajNotatek,
              pliki: (
                otworz: () => _plik((pliki) => pliki.otworz(l10n)),
                ostatnie: [
                  for (final sciezka in ref.watch(ostatnioOtwieraneProvider))
                    (
                      nazwa: nazwaPliku(sciezka),
                      otworz: () =>
                          _plik((pliki) => pliki.otworzOstatni(l10n, sciezka)),
                    ),
                ],
                zapisz: () => _plik((pliki) => pliki.zapisz(l10n, czyNadpisac)),
                zapiszJako: () =>
                    _plik((pliki) => pliki.zapiszJako(l10n, czyNadpisac)),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (ref.watch(pokazListeProvider)) ...[
                    SizedBox(
                      width: _szerokoscListy,
                      child: FocusTraversalGroup(
                        child: Column(
                          children: [
                            Padding(
                              padding: const EdgeInsets.all(8),
                              child: CallbackShortcuts(
                                bindings: {
                                  const SingleActivator(
                                    LogicalKeyboardKey.escape,
                                  ): _wrocDoEdytora,
                                },
                                child: TextField(
                                  controller: _szukaj,
                                  focusNode: _fokusSzukania,
                                  decoration: InputDecoration(
                                    prefixIcon: const Icon(Icons.search),
                                    hintText: context.l10n.skrotySzukaj,
                                  ),
                                  onChanged: (_) => setState(() {}),
                                ),
                              ),
                            ),
                            Expanded(
                              child: Shortcuts(
                                shortcuts: skrotyListy,
                                child: ListaPrzeciagana(filtr: _szukaj.text),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    UchwytPodzialu(
                      przesun: _przesunPodzial,
                      przywroc: () =>
                          setState(() => _szerokoscListy = _domyslnaSzerokosc),
                    ),
                  ],
                  Expanded(
                    child: FocusScope(
                      node: _fokusEdytora,
                      child: biezaca == null
                          ? Center(child: Text(context.l10n.menuPusto))
                          : PowiekszanieMysza(
                              child: EdytorNotatki(
                                key: ValueKey(biezaca.numer),
                                notatka: biezaca,
                              ),
                            ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
