import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

import 'zadanie.dart';

part 'zadania.freezed.dart';

/// Wynik próby dodania zadania: dokładnie jeden z trzech wariantów.
@freezed
sealed class WynikDodania with _$WynikDodania {
  const factory WynikDodania.dodano(Zadanie zadanie) = Dodano;
  const factory WynikDodania.pustyTytul() = PustyTytul;
  const factory WynikDodania.duplikat(String tytul) = Duplikat;
}

/// Lista zadań w pamięci. Każda metoda tworzy nową listę.
class Zadania extends Notifier<List<Zadanie>> {
  @override
  List<Zadanie> build() => const [];

  WynikDodania dodaj(String tytul) {
    final oczyszczony = tytul.trim();
    if (oczyszczony.isEmpty) return const WynikDodania.pustyTytul();
    final maly = oczyszczony.toLowerCase();
    if (state.any((z) => z.tytul.toLowerCase() == maly)) {
      return WynikDodania.duplikat(oczyszczony);
    }
    final id = state.fold(0, (najwieksze, z) => max(najwieksze, z.id)) + 1;
    final zadanie = Zadanie(id: id, tytul: oczyszczony);
    state = [...state, zadanie];
    return WynikDodania.dodano(zadanie);
  }

  void przelacz(int id) {
    state = [
      for (final z in state)
        if (z.id == id) z.copyWith(zrobione: !z.zrobione) else z,
    ];
  }

  void usun(int id) {
    state = [
      for (final z in state)
        if (z.id != id) z,
    ];
  }

  void usunZrobione() {
    state = [
      for (final z in state)
        if (!z.zrobione) z,
    ];
  }

  /// Powiadamiaj tylko wtedy, gdy zmieniła się zawartość listy.
  @override
  bool updateShouldNotify(List<Zadanie> previous, List<Zadanie> next) =>
      !listEquals(previous, next);
}

final zadaniaProvider = NotifierProvider<Zadania, List<Zadanie>>(Zadania.new);

/// Które zadania pokazać.
enum Filtr { wszystkie, aktywne, zrobione }

class FiltrZadan extends Notifier<Filtr> {
  @override
  Filtr build() => Filtr.wszystkie;

  void ustaw(Filtr filtr) => state = filtr;
}

final filtrProvider = NotifierProvider<FiltrZadan, Filtr>(FiltrZadan.new);

/// Zadania po zastosowaniu filtra.
final widoczneZadaniaProvider = Provider<List<Zadanie>>((ref) {
  final zadania = ref.watch(zadaniaProvider);
  return switch (ref.watch(filtrProvider)) {
    Filtr.wszystkie => zadania,
    Filtr.aktywne => [
      for (final z in zadania)
        if (!z.zrobione) z,
    ],
    Filtr.zrobione => [
      for (final z in zadania)
        if (z.zrobione) z,
    ],
  };
});

/// Ile zadań zostało do zrobienia.
final pozostaloProvider = Provider<int>((ref) {
  return ref.watch(zadaniaProvider).where((z) => !z.zrobione).length;
});
