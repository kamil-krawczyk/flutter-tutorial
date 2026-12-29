import 'dart:ui' show AppExitType;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../m1_1/okno.dart' show oknoProvider;
import '../m1_2/menu.dart';
import '../m1_2/notatnik.dart';
import '../m1_2/notatnik_z_menu.dart';
import '../m1_2/ustawienia.dart';
import '../wspolne/aplikacja.dart';
import '../m1_3/skroty.dart';
import '../m1_4/podzial.dart';
import '../m1_4/powiekszenie.dart';
import 'lista_przeciagana.dart';
import 'upuszczanie.dart';

void main() {
  runApp(
    const ProviderScope(
      child: AplikacjaNotatnika(
        // Pliki można upuścić w dowolnym miejscu okna.
        ekran: UpuszczaniePlikow(child: EkranPrzeciagania()),
      ),
    ),
  );
}

class EkranPrzeciagania extends ConsumerStatefulWidget {
  const EkranPrzeciagania({super.key});

  @override
  ConsumerState<EkranPrzeciagania> createState() => _EkranPrzeciaganiaState();
}

class _EkranPrzeciaganiaState extends ConsumerState<EkranPrzeciagania> {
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

  @override
  Widget build(BuildContext context) {
    final notatnik = ref.read(notatnikProvider.notifier);
    final stan = ref.watch(notatnikProvider);
    final biezaca = stan.biezaca;
    return Scaffold(
      body: Shortcuts(
        shortcuts: skrotyNotatnika(),
        child: Actions(
          actions: {
            NowaNotatkaIntent: CallbackAction<NowaNotatkaIntent>(
              onInvoke: (_) => notatnik.nowa(),
            ),
            ZapiszIntent: CallbackAction<ZapiszIntent>(
              onInvoke: (_) => notatnik.zapisz(),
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
