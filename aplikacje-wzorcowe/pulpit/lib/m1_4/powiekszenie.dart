import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// Czy wciśnięty jest modyfikator powiększania: Cmd na macOS, Ctrl na
/// pozostałych systemach (jak w skrótach z modułu 1.3).
bool modyfikatorPowiekszania() => defaultTargetPlatform == TargetPlatform.macOS
    ? HardwareKeyboard.instance.isMetaPressed
    : HardwareKeyboard.instance.isControlPressed;

/// Powiększa tekst poddrzewa (50–300%): kółkiem myszy z Cmd albo Ctrl
/// i gestem szczypania na touchpadzie.
class PowiekszanieMysza extends StatefulWidget {
  const PowiekszanieMysza({super.key, required this.child});

  final Widget child;

  @override
  State<PowiekszanieMysza> createState() => _PowiekszanieMyszaState();
}

class _PowiekszanieMyszaState extends State<PowiekszanieMysza> {
  var _skala = 1.0;
  var _skalaPrzedGestem = 1.0;
  var _modyfikator = false;

  @override
  void initState() {
    super.initState();
    HardwareKeyboard.instance.addHandler(_klawisz);
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_klawisz);
    super.dispose();
  }

  /// Tylko obserwuje klawiaturę: false oddaje zdarzenie dalej.
  bool _klawisz(KeyEvent zdarzenie) {
    final wcisniety = modyfikatorPowiekszania();
    if (wcisniety != _modyfikator) setState(() => _modyfikator = wcisniety);
    return false;
  }

  void _ustaw(double skala) => setState(() => _skala = skala.clamp(0.5, 3.0));

  void _kolko(PointerSignalEvent zdarzenie) {
    if (zdarzenie is! PointerScrollEvent || !_modyfikator) return;
    // Zdarzenie dostaje tylko pierwszy zarejestrowany: przewijanie
    // i powiększanie nie wykonają się naraz.
    GestureBinding.instance.pointerSignalResolver.register(zdarzenie, (_) {
      // Przewijanie w górę (ujemne dy) powiększa, w dół pomniejsza.
      _ustaw(_skala * (zdarzenie.scrollDelta.dy < 0 ? 1.1 : 1 / 1.1));
    });
  }

  @override
  Widget build(BuildContext context) {
    final zachowanie = ScrollConfiguration.of(context);
    final systemowa = MediaQuery.textScalerOf(context).scale(1);
    return Listener(
      onPointerSignal: _kolko,
      onPointerPanZoomStart: (_) => _skalaPrzedGestem = _skala,
      onPointerPanZoomUpdate: (zdarzenie) {
        // Przesuwanie dwoma palcami bez szczypania ma skalę 1.
        if (zdarzenie.scale != 1) _ustaw(_skalaPrzedGestem * zdarzenie.scale);
      },
      child: ScrollConfiguration(
        // Z wciśniętym modyfikatorem pole pod spodem nie przewija się,
        // więc kółko należy tylko do powiększania.
        behavior: zachowanie.copyWith(
          physics: _modyfikator ? const NeverScrollableScrollPhysics() : null,
        ),
        child: MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(systemowa * _skala)),
          child: widget.child,
        ),
      ),
    );
  }
}
