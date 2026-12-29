import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/gestures.dart' show kPrimaryButton, kSecondaryButton;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// Menu kontekstowe poddrzewa: prawy przycisk, Ctrl+klik na macOS
/// oraz z klawiatury Shift+F10 albo klawisz Menu, gdy fokus jest w środku.
class ZMenuKontekstowym extends StatefulWidget {
  const ZMenuKontekstowym({
    super.key,
    required this.menuChildren,
    required this.child,
  });

  final List<Widget> menuChildren;
  final Widget child;

  @override
  State<ZMenuKontekstowym> createState() => _ZMenuKontekstowymState();
}

class _ZMenuKontekstowymState extends State<ZMenuKontekstowym> {
  final _menu = MenuController();

  void _otworz(Offset miejsce) => _menu.open(position: miejsce);

  @override
  Widget build(BuildContext context) {
    return MenuAnchor(
      controller: _menu,
      menuChildren: widget.menuChildren,
      child: CallbackShortcuts(
        bindings: {
          // Z klawiatury nie ma miejsca kliknięcia: menu przy lewym górnym
          // rogu poddrzewa.
          const SingleActivator(LogicalKeyboardKey.f10, shift: true): () =>
              _otworz(const Offset(16, 16)),
          const SingleActivator(LogicalKeyboardKey.contextMenu): () =>
              _otworz(const Offset(16, 16)),
        },
        child: Listener(
          onPointerDown: (zdarzenie) {
            final macCtrl =
                defaultTargetPlatform == TargetPlatform.macOS &&
                zdarzenie.buttons == kPrimaryButton &&
                HardwareKeyboard.instance.isControlPressed;
            if (zdarzenie.buttons == kSecondaryButton || macCtrl) {
              _otworz(zdarzenie.localPosition);
            }
          },
          child: widget.child,
        ),
      ),
    );
  }
}
