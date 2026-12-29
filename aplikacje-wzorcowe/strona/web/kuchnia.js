// Skrypt strony z przepisami, niezależny od Fluttera. Ładuje go web/index.html,
// a aplikacja woła go przez dart:js_interop (moduł 2.1).
'use strict';

window.kuchnia = {
  wersja: '1.0',

  // Lista zakupów jako fragment HTML: nagłówek i lista punktowana.
  // Znaki specjalne zamienia na encje, więc tekst nie stanie się kodem HTML.
  listaZakupowHtml(tytul, pozycje) {
    if (!Array.isArray(pozycje) || pozycje.length === 0) {
      // Zwykły Error z własną nazwą, a nie RangeError: dart2js zamienia
      // RangeError i TypeError na błędy Darta i nazwa by przepadła.
      const blad = new Error('lista zakupów jest pusta');
      blad.name = 'PustaLista';
      throw blad;
    }
    const encje = { '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;' };
    const bezpieczny = (tekst) => String(tekst).replace(/[&<>"]/g, (z) => encje[z]);
    const punkty = pozycje.map((p) => `<li>${bezpieczny(p)}</li>`).join('');
    return `<h1>${bezpieczny(tytul)}</h1><ul>${punkty}</ul>`;
  },
};
