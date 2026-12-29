// Przeglądarka z Darta: adresy, service worker i trwałość danych (web 4.1).
// Poza przeglądarką te same funkcje nic nie robią, więc wspólny kod
// (lib/main.dart, rama) woła je bez sprawdzania platformy.
export 'przegladarka_brak.dart'
    if (dart.library.js_interop) 'przegladarka_web.dart';
