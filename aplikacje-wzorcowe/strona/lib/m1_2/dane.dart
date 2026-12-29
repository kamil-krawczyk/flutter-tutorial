/// Przepis na stronie: identyfikator z adresu, nazwa, czas i treść.
class Przepis {
  const Przepis({
    required this.id,
    required this.nazwa,
    required this.minuty,
    required this.skladniki,
    required this.kroki,
  });

  /// Fragment adresu: `/przepis/<id>`.
  final String id;
  final String nazwa;
  final int minuty;
  final List<String> skladniki;
  final List<String> kroki;
}

/// Kilka przepisów na przykład. To treść strony, nie teksty interfejsu,
/// więc nie ma jej w ARB (prawdziwa strona pobrałaby ją z serwera).
const przepisy = [
  Przepis(
    id: 'zupa-dyniowa',
    nazwa: 'Zupa dyniowa',
    minuty: 40,
    skladniki: ['1 kg dyni', '1 cebula', '2 marchewki', '1 l bulionu'],
    kroki: [
      'Pokrój warzywa w kostkę.',
      'Zalej bulionem i gotuj 25 minut.',
      'Zmiksuj na gładko i dopraw.',
    ],
  ),
  Przepis(
    id: 'placki-z-cukinii',
    nazwa: 'Placki z cukinii',
    minuty: 30,
    skladniki: ['2 cukinie', '2 jajka', '4 łyżki mąki', 'sól i pieprz'],
    kroki: [
      'Zetrzyj cukinię i odciśnij wodę.',
      'Wymieszaj z jajkami i mąką.',
      'Smaż małe placki z obu stron.',
    ],
  ),
  Przepis(
    id: 'risotto-z-pieczarkami',
    nazwa: 'Risotto z pieczarkami',
    minuty: 45,
    skladniki: ['300 g ryżu arborio', '400 g pieczarek', '1 l bulionu'],
    kroki: [
      'Podsmaż pieczarki i odłóż.',
      'Praż ryż, dolewaj bulion po chochli.',
      'Na koniec dodaj pieczarki.',
    ],
  ),
];

/// Przepis o danym identyfikatorze albo null, gdy adres jest zły.
Przepis? znajdzPrzepis(String id) {
  for (final przepis in przepisy) {
    if (przepis.id == id) return przepis;
  }
  return null;
}
