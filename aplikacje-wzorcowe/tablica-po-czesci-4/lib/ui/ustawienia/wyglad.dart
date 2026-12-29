import 'dart:convert';

import 'package:material_ui/material_ui.dart';

import '../../wspolne/skorki.dart';

/// Skale tekstu do wyboru; null to „jak w systemie”.
const skaleTekstu = [null, 1.0, 1.5, 2.0];

/// Wartość „bez zmiany” w [Wyglad.copyWith] dla pola, które może być null.
const _bezZmiany = Object();

/// Wygląd wybrany w ustawieniach: akcent, skórka i dostępność.
@immutable
class Wyglad {
  const Wyglad({
    this.akcent = 'niebieski',
    this.skorka = 'domyslna',
    this.skalaTekstu,
    this.wysokiKontrast = false,
    this.wiekszeKontrolki = false,
  });

  /// Odczyt zapisu. Pole, którego ta wersja aplikacji nie zna albo nie
  /// rozumie, dostaje wartość domyślną; reszta zostaje.
  factory Wyglad.zJson(String tekst) {
    const d = Wyglad();
    final Map<String, Object?> json;
    try {
      final odczyt = jsonDecode(tekst);
      if (odczyt is! Map<String, Object?>) return d;
      json = odczyt;
    } on FormatException {
      return d;
    }
    T pole<T>(String nazwa, T domyslna, bool Function(T) poprawna) =>
        switch (json[nazwa]) {
          final T wartosc when poprawna(wartosc) => wartosc,
          _ => domyslna,
        };
    return Wyglad(
      akcent: pole('akcent', d.akcent, akcenty.containsKey),
      skorka: pole('skorka', d.skorka, (id) => skorki.any((s) => s.id == id)),
      // JSON nie odróżnia 1 od 1.0: jsonDecode daje int albo double.
      skalaTekstu: pole<num?>(
        'skalaTekstu',
        null,
        (s) => skaleTekstu.contains(s?.toDouble()),
      )?.toDouble(),
      wysokiKontrast: pole('wysokiKontrast', false, (_) => true),
      wiekszeKontrolki: pole('wiekszeKontrolki', false, (_) => true),
    );
  }

  /// Klucz w ARB i w [akcenty].
  final String akcent;

  /// Identyfikator skórki z [skorki].
  final String skorka;

  /// Skala tekstu z [skaleTekstu]; null: jak w systemie.
  final double? skalaTekstu;
  final bool wysokiKontrast;
  final bool wiekszeKontrolki;

  String doJson() => jsonEncode({
    'akcent': akcent,
    'skorka': skorka,
    'skalaTekstu': skalaTekstu,
    'wysokiKontrast': wysokiKontrast,
    'wiekszeKontrolki': wiekszeKontrolki,
  });

  /// Kopia ze zmienionymi polami. skalaTekstu przyjmuje też null
  /// („jak w systemie”), dlatego brak argumentu to osobna wartość.
  Wyglad copyWith({
    String? akcent,
    String? skorka,
    Object? skalaTekstu = _bezZmiany,
    bool? wysokiKontrast,
    bool? wiekszeKontrolki,
  }) => Wyglad(
    akcent: akcent ?? this.akcent,
    skorka: skorka ?? this.skorka,
    skalaTekstu: identical(skalaTekstu, _bezZmiany)
        ? this.skalaTekstu
        : skalaTekstu as double?,
    wysokiKontrast: wysokiKontrast ?? this.wysokiKontrast,
    wiekszeKontrolki: wiekszeKontrolki ?? this.wiekszeKontrolki,
  );

  @override
  bool operator ==(Object other) =>
      other is Wyglad &&
      other.akcent == akcent &&
      other.skorka == skorka &&
      other.skalaTekstu == skalaTekstu &&
      other.wysokiKontrast == wysokiKontrast &&
      other.wiekszeKontrolki == wiekszeKontrolki;

  @override
  int get hashCode => Object.hash(
    akcent,
    skorka,
    skalaTekstu,
    wysokiKontrast,
    wiekszeKontrolki,
  );
}

/// Dane z systemu uzupełnione o wybór w aplikacji (moduł 2.6): wybrana
/// skala zastępuje systemową, a wysoki kontrast z systemu zostaje.
MediaQueryData zUstawieniami(MediaQueryData system, Wyglad wyglad) =>
    system.copyWith(
      textScaler: switch (wyglad.skalaTekstu) {
        null => system.textScaler,
        final skala => TextScaler.linear(skala),
      },
      highContrast: system.highContrast || wyglad.wysokiKontrast,
    );
