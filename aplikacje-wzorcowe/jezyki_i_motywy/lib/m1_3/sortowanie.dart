/// Polski alfabet z literami spoza niego (q, v, x) na miejscach z łacińskiego.
const _alfabet = 'aąbcćdeęfghijklłmnńoópqrsśtuvwxyzźż';

/// Waga znaku: litery według polskiego alfabetu (bez rozróżniania wielkości),
/// pozostałe znaki (spacje, cyfry) według kodu, przed literami.
int _waga(String znak) {
  final pozycja = _alfabet.indexOf(znak.toLowerCase());
  return pozycja < 0 ? znak.codeUnitAt(0) : 0x10000 + pozycja;
}

/// Porównuje napisy według polskiego alfabetu: a < ą < b … ł … ś … ź < ż.
/// Przy tych samych literach wielka jest przed małą (Ala < ala).
///
/// Uproszczenie: litery spoza polskiego alfabetu (é, ü) mają wagę kodu
/// znaku, więc trafiają przed „a”. Pełną kolację daje ICU (np. Intl.Collator
/// w przeglądarce), której Dart ani intl nie mają.
int porownajPoPolsku(String a, String b) {
  final wspolna = a.length < b.length ? a.length : b.length;
  for (var i = 0; i < wspolna; i++) {
    final roznica = _waga(a[i]) - _waga(b[i]);
    if (roznica != 0) return roznica;
  }
  if (a.length != b.length) return a.length - b.length;
  return a.compareTo(b);
}
