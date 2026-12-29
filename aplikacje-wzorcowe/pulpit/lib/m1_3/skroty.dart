import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../m1_2/menu.dart' show skrot;

/// Polecenia notatnika jako intencje: co użytkownik chce zrobić,
/// bez tego, jak (klawisz, menu) i kto to wykona.
class NowaNotatkaIntent extends Intent {
  const NowaNotatkaIntent();
}

class ZapiszIntent extends Intent {
  const ZapiszIntent();
}

class ZamknijNotatkeIntent extends Intent {
  const ZamknijNotatkeIntent();
}

class ZakonczIntent extends Intent {
  const ZakonczIntent();
}

class SzukajIntent extends Intent {
  const SzukajIntent();
}

/// Skróty całego ekranu: zawsze z Cmd (macOS) albo Ctrl (Linux).
Map<ShortcutActivator, Intent> skrotyNotatnika() => {
  skrot(LogicalKeyboardKey.keyN): const NowaNotatkaIntent(),
  skrot(LogicalKeyboardKey.keyS): const ZapiszIntent(),
  skrot(LogicalKeyboardKey.keyW): const ZamknijNotatkeIntent(),
  skrot(LogicalKeyboardKey.keyF): const SzukajIntent(),
  skrot(LogicalKeyboardKey.keyQ): const ZakonczIntent(),
};

/// Skróty listy notatek: bez modyfikatora, więc tylko tam, gdzie nie
/// ma pola tekstowego.
const skrotyListy = <ShortcutActivator, Intent>{
  SingleActivator(LogicalKeyboardKey.delete): ZamknijNotatkeIntent(),
  SingleActivator(LogicalKeyboardKey.backspace): ZamknijNotatkeIntent(),
};
