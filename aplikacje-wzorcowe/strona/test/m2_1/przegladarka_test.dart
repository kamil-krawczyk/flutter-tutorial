@TestOn('browser')
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:strona/m2_1/kuchnia.dart';
import 'package:strona/m2_1/przegladarka.dart';
import 'package:strona/m2_1/przegladarka_web.dart';
import 'package:web/web.dart' as web;

const ListaZakupow lista = (tytul: 'Zupa <dyniowa>', pozycje: ['1 kg dyni']);

void main() {
  test('bez skryptu kuchnia.js: czytelny StateError', () {
    expect(kuchnia, isNull);
    expect(() => listaZakupowHtml('Zupa', ['dynia']), throwsStateError);
  });

  group('ze skryptem kuchnia.js', () {
    setUpAll(() {
      // Ta sama funkcja co w web/kuchnia.js, w wersji skróconej.
      web.document.head!.append(
        web.HTMLScriptElement()
          ..text = '''
            window.kuchnia = {
              wersja: 'test',
              listaZakupowHtml(tytul, pozycje) {
                if (pozycje.length === 0) {
                  const blad = new Error('lista zakupów jest pusta');
                  blad.name = 'PustaLista';
                  throw blad;
                }
                const e = (t) => t.replace(/</g, '&lt;').replace(/>/g, '&gt;');
                return '<h1>' + e(tytul) + '</h1><ul>' +
                  pozycje.map((p) => '<li>' + e(p) + '</li>').join('') + '</ul>';
              },
            };
          ''',
      );
    });

    test('Dart woła funkcję ze skryptu strony', () {
      expect(kuchnia!.wersja, 'test');
      expect(
        listaZakupowHtml(lista.tytul, lista.pozycje),
        '<h1>Zupa &lt;dyniowa&gt;</h1><ul><li>1 kg dyni</li></ul>',
      );
    });

    test('Error ze skryptu staje się BladPrzegladarki', () {
      expect(
        PrzegladarkaWeb().kopiujListe((tytul: 'Zupa', pozycje: [])),
        throwsA(
          isA<BladPrzegladarki>()
              .having((b) => b.nazwa, 'nazwa', 'PustaLista')
              .having(
                (b) => b.komunikat,
                'komunikat',
                'lista zakupów jest pusta',
              ),
        ),
      );
    });

    test('schowek bez gestu użytkownika: NotAllowedError', () {
      expect(
        PrzegladarkaWeb().kopiujListe(lista),
        throwsA(
          isA<BladPrzegladarki>().having(
            (b) => b.nazwa,
            'nazwa',
            'NotAllowedError',
          ),
        ),
      );
    });
  });

  test('matchMedia i navigator.share w Chrome', () {
    final przegladarka = PrzegladarkaWeb();
    expect(
      przegladarka.ciemnyMotyw,
      web.window.matchMedia('(prefers-color-scheme: dark)').matches,
    );
    expect(przegladarka.umieUdostepniac, isTrue);
  });
}
