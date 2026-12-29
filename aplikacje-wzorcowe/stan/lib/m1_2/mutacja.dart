import 'package:flutter_riverpod/flutter_riverpod.dart';

/// ❌ Zmienia listę w miejscu. Stan się zmienia, ale nikt się o tym nie dowie.
class TytulyWMiejscu extends Notifier<List<String>> {
  @override
  List<String> build() => [];

  void dodaj(String tytul) {
    state.add(tytul); // ❌ ta sama lista, zmieniona w miejscu
    state = state; // nic nie daje: stara i nowa wartość to ten sam obiekt
  }
}

final tytulyWMiejscuProvider = NotifierProvider<TytulyWMiejscu, List<String>>(
  TytulyWMiejscu.new,
);

/// ✅ Każda zmiana tworzy nową listę.
class Tytuly extends Notifier<List<String>> {
  @override
  List<String> build() => [];

  void dodaj(String tytul) => state = [...state, tytul];
}

final tytulyProvider = NotifierProvider<Tytuly, List<String>>(Tytuly.new);
