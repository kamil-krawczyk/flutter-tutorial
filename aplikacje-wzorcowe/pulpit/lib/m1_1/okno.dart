import 'dart:async';
import 'dart:ui' show AppExitResponse;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:window_manager/window_manager.dart';

import '../wspolne/aplikacja.dart';
import 'geometria.dart';
import 'preferencje.dart';

part 'okno.g.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final preferencje = await SharedPreferencesWithCache.create(
    cacheOptions: const SharedPreferencesWithCacheOptions(
      allowList: {GeometriaOkna.klucz},
    ),
  );
  final kontener = ProviderContainer(
    overrides: [preferencjeProvider.overrideWithValue(preferencje)],
  );
  final okno = kontener.read(oknoProvider);
  if (okno != null) przygotujOkno(okno, kontener);
  runApp(
    UncontrolledProviderScope(
      container: kontener,
      child: const AplikacjaPrzykladu(ekran: EkranOkna()),
    ),
  );
}

/// Natywne okno aplikacji albo null (np. w testach, gdzie okna nie ma).
@Riverpod(keepAlive: true)
Window? okno(Ref ref) => WindowManager.instance.getCurrent();

/// Ile czekać po ostatnim ruchu okna, zanim zapiszemy geometrię.
const zwlokaZapisu = Duration(milliseconds: 500);

/// Przywraca geometrię z poprzedniego uruchomienia i śledzi jej zmiany.
void przygotujOkno(Window okno, ProviderContainer kontener) {
  final zapisana = kontener.read(geometriaOknaProvider);
  if (zapisana != null) okno.contentBounds = zapisana.toNative();
  Timer? zapis;
  okno.addListener((zdarzenie) {
    if (zdarzenie is! WindowMovedEvent && zdarzenie is! WindowResizedEvent) {
      return;
    }
    // Zapis po chwili spokoju: przeciąganie okna to dziesiątki zdarzeń.
    zapis?.cancel();
    zapis = Timer(zwlokaZapisu, () {
      // Pełny ekran i minimalizacja to nie geometria, do której wracamy.
      if (okno.isFullScreen || okno.isMinimized) return;
      kontener
          .read(geometriaOknaProvider.notifier)
          .zapamietaj(okno.contentBounds.toRect());
    });
  });
}

/// Czy notatka ma zmiany, których użytkownik nie zapisał.
@riverpod
class Niezapisane extends _$Niezapisane {
  @override
  bool build() => false;

  void ustaw(bool wartosc) => state = wartosc;
}

class EkranOkna extends ConsumerStatefulWidget {
  const EkranOkna({super.key});

  @override
  ConsumerState<EkranOkna> createState() => _EkranOknaState();
}

class _EkranOknaState extends ConsumerState<EkranOkna> {
  late final AppLifecycleListener _cyklZycia;

  @override
  void initState() {
    super.initState();
    _cyklZycia = AppLifecycleListener(onExitRequested: _pytajPrzedWyjsciem);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Tytuł okna z tłumaczeń; zmieni się razem z językiem aplikacji.
    ref.read(oknoProvider)?.title = context.l10n.tytulAplikacji;
  }

  @override
  void dispose() {
    _cyklZycia.dispose();
    super.dispose();
  }

  Future<AppExitResponse> _pytajPrzedWyjsciem() async {
    if (!ref.read(niezapisaneProvider)) return AppExitResponse.exit;
    final zamknac = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(context.l10n.oknoZamknacTytul),
        content: Text(context.l10n.oknoZamknacTresc),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(context.l10n.anuluj),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(context.l10n.oknoZamknijBezZapisu),
          ),
        ],
      ),
    );
    return zamknac == true ? AppExitResponse.exit : AppExitResponse.cancel;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final okno = ref.watch(oknoProvider);
    final geometria = ref.watch(geometriaOknaProvider);
    final niezapisane = ref.watch(niezapisaneProvider);
    final rozmiar = MediaQuery.sizeOf(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.tytulAplikacji),
        actions: [
          IconButton(
            tooltip: l10n.oknoWysrodkuj,
            onPressed: okno?.center,
            icon: const Icon(Icons.center_focus_strong),
          ),
          IconButton(
            tooltip: l10n.oknoPelnyEkran,
            onPressed: okno == null
                ? null
                : () => okno.isFullScreen = !okno.isFullScreen,
            icon: const Icon(Icons.fullscreen),
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 12,
          children: [
            Text(
              l10n.oknoRozmiar(rozmiar.width.round(), rozmiar.height.round()),
            ),
            Text(
              geometria == null
                  ? l10n.oknoBrakGeometrii
                  : l10n.oknoGeometria(
                      geometria.left.round(),
                      geometria.top.round(),
                      geometria.width.round(),
                      geometria.height.round(),
                    ),
            ),
            Expanded(
              child: TextField(
                expands: true,
                maxLines: null,
                textAlignVertical: TextAlignVertical.top,
                decoration: InputDecoration(
                  border: const OutlineInputBorder(),
                  hintText: l10n.oknoPodpowiedz,
                ),
                onChanged: (_) =>
                    ref.read(niezapisaneProvider.notifier).ustaw(true),
              ),
            ),
            Row(
              spacing: 12,
              children: [
                FilledButton(
                  onPressed: niezapisane
                      ? () =>
                            ref.read(niezapisaneProvider.notifier).ustaw(false)
                      : null,
                  child: Text(l10n.oknoZapisz),
                ),
                Text(niezapisane ? l10n.oknoNiezapisane : l10n.oknoZapisane),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
