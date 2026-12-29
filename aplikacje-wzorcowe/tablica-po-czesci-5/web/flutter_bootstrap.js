{{flutter_js}}
{{flutter_build_config}}
_flutter.loader.load({
  config: {
    // Tablica świadomie działa bez nagłówków COOP i COEP (web 4.1): Skwasm
    // rysuje w jednym wątku, a drift trzyma bazę w IndexedDB. Ostrzeżenie
    // silnika o wielowątkowości niczego tu nie zmieni, więc go wyciszamy.
    suppressMultithreadingWarning: true,
    // Czcionka dla arabskiego z serwera aplikacji (web/fonty/), nie
    // z fonts.gstatic.com: działa bez sieci i z polityką CSP 'self'.
    fontFallbackBaseUrl: 'fonty/',
  },
});
