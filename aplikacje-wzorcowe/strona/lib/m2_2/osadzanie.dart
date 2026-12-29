import 'dart:js_interop';
import 'dart:ui' show FlutterView;
import 'dart:ui_web' as ui_web;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:web/web.dart' as web;

import '../l10n/app_localizations.dart';
import '../wspolne/aplikacja.dart';
import '../wspolne/motyw.dart';
import '../wspolne/wybor_jezyka.dart';
import 'licznik_porcji.dart';

void main() {
  final binding = WidgetsFlutterBinding.ensureInitialized();
  final widok = binding.platformDispatcher.implicitView;
  if (widok != null) {
    // Jeden widok: cała strona albo element z config.hostElement.
    runApp(ProviderScope(child: KalkulatorNaStronie(viewId: widok.viewId)));
  } else {
    // multiViewEnabled: widoki dodaje strona przez app.addView(…).
    runWidget(
      ProviderScope(
        child: WszystkieWidoki(
          budujWidok: (widok) => KalkulatorNaStronie(viewId: widok.viewId),
        ),
      ),
    );
  }
}

/// Po jednym [View] dla każdego widoku, który strona dodała.
class WszystkieWidoki extends StatefulWidget {
  const WszystkieWidoki({super.key, required this.budujWidok});

  final Widget Function(FlutterView widok) budujWidok;

  @override
  State<WszystkieWidoki> createState() => _WszystkieWidokiState();
}

class _WszystkieWidokiState extends State<WszystkieWidoki>
    with WidgetsBindingObserver {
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

  // Silnik zgłasza tu także dodanie i usunięcie widoku.
  @override
  void didChangeMetrics() => setState(() {});

  @override
  Widget build(BuildContext context) {
    final widoki = WidgetsBinding.instance.platformDispatcher.views;
    return ViewCollection(
      views: [
        for (final widok in widoki)
          View(
            key: ValueKey(widok.viewId),
            view: widok,
            child: widget.budujWidok(widok),
          ),
      ],
    );
  }
}

/// Licznik porcji połączony z elementem strony, w którym siedzi widok.
class KalkulatorNaStronie extends StatefulWidget {
  const KalkulatorNaStronie({super.key, required this.viewId});

  final int viewId;

  @override
  State<KalkulatorNaStronie> createState() => _KalkulatorNaStronieState();
}

class _KalkulatorNaStronieState extends State<KalkulatorNaStronie> {
  late final web.HTMLElement _host;
  late final JSFunction _sluchacz;
  late int _porcje;

  @override
  void initState() {
    super.initState();
    _host = ui_web.views.getHostElement(widget.viewId)! as web.HTMLElement;
    _porcje = _porcjeNaStart();
    _sluchacz = _ustawZeStrony.toJS;
    _host.addEventListener('ustaw-porcje', _sluchacz);
  }

  @override
  void dispose() {
    _host.removeEventListener('ustaw-porcje', _sluchacz);
    super.dispose();
  }

  /// initialData z app.addView(…), a bez niej atrybut data-porcje.
  int _porcjeNaStart() {
    final dane = ui_web.views.getInitialData(widget.viewId).dartify();
    if (dane case {'porcje': final num porcje}) return porcje.toInt();
    return int.tryParse(_host.getAttribute('data-porcje') ?? '') ?? 4;
  }

  /// Strona → Flutter: zdarzenie „ustaw-porcje” na elemencie widoku.
  void _ustawZeStrony(web.CustomEvent zdarzenie) {
    if (zdarzenie.detail.dartify() case final num porcje) {
      _zmien(porcje.toInt());
    }
  }

  /// Flutter → strona: zdarzenie „porcje”, które wypływa w górę drzewa.
  void _zmien(int porcje) {
    setState(() => _porcje = porcje);
    _host.dispatchEvent(
      web.CustomEvent(
        'porcje',
        web.CustomEventInit(detail: porcje.toJS, bubbles: true),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      // Bez tytułu: <title> należy do strony, nie do osadzonej aplikacji.
      title: null,
      theme: motyw(Brightness.light),
      darkTheme: motyw(Brightness.dark),
      themeMode: trybMotywuUruchomienia(),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: jezykUruchomienia(),
      localeListResolutionCallback: wybierzJezyk,
      debugShowCheckedModeBanner: false,
      home: Material(
        child: Center(
          child: LicznikPorcji(porcje: _porcje, poZmianie: _zmien),
        ),
      ),
    );
  }
}
