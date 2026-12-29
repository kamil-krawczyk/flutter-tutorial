import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:material_ui/material_ui.dart';

/// Powiększa (krok 1) albo pomniejsza (krok -1) tekst.
class PowiekszIntent extends Intent {
  const PowiekszIntent(this.krok);

  final int krok;
}

/// Cmd/Ctrl z „+” i „-”: liczy się znak, nie klawisz, bo „+” leży
/// w różnych miejscach różnych układów klawiatury.
Map<ShortcutActivator, Intent> skrotyPowiekszenia() {
  final mac = defaultTargetPlatform == TargetPlatform.macOS;
  return {
    CharacterActivator('+', meta: mac, control: !mac): const PowiekszIntent(1),
    CharacterActivator('-', meta: mac, control: !mac): const PowiekszIntent(-1),
  };
}

/// Skaluje tekst poddrzewa od 50% do 300% w krokach co 10%.
class ZPowiekszeniem extends StatefulWidget {
  const ZPowiekszeniem({super.key, required this.child});

  final Widget child;

  @override
  State<ZPowiekszeniem> createState() => _ZPowiekszeniemState();
}

class _ZPowiekszeniemState extends State<ZPowiekszeniem> {
  var _procent = 100;

  @override
  Widget build(BuildContext context) {
    return Shortcuts(
      shortcuts: skrotyPowiekszenia(),
      child: Actions(
        actions: {
          PowiekszIntent: CallbackAction<PowiekszIntent>(
            onInvoke: (intencja) => setState(
              () => _procent = (_procent + 10 * intencja.krok).clamp(50, 300),
            ),
          ),
        },
        child: MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(_procent / 100)),
          child: widget.child,
        ),
      ),
    );
  }
}
