import 'dart:async';

import 'package:http/http.dart' as http;
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../dane/preferencje.dart';
import '../../dane/repozytoria_api.dart';
import '../../dane/zapisane_projekty.dart';
import '../../domena/model.dart';
import '../../sesja/sesja.dart';

part 'projekty.g.dart';

/// Projekty zalogowanego użytkownika. Bez sieci: ostatnia lista, jaką
/// dostaliśmy od serwera (web 4.1), o ile jest.
@riverpod
Future<List<Project>> projekty(Ref ref) async {
  // Inny użytkownik ma inne projekty: zmiana sesji przelicza listę.
  final zapisane = switch (ref.watch(sesjaProvider).value) {
    Zalogowany(:final email) => ZapisaneProjekty(
      ref.watch(preferencjeProvider),
      email,
    ),
    _ => null,
  };
  final repozytorium = ref.watch(repozytoriumProjektowProvider);
  try {
    final projekty = await repozytorium.pobierzProjekty();
    await zapisane?.zapisz(projekty);
    return projekty;
  } on Exception catch (blad) {
    // Tylko brak połączenia; odpowiedź serwera (np. 403) idzie dalej.
    final bezSieci = blad is http.ClientException || blad is TimeoutException;
    if (bezSieci) {
      if (await zapisane?.wczytaj() case final lista?) return lista;
    }
    rethrow;
  }
}

/// Jeden projekt z listy albo null, gdy go nie ma (lub nie masz dostępu).
@riverpod
Future<Project?> projekt(Ref ref, int id) async {
  final projekty = await ref.watch(projektyProvider.future);
  return projekty.where((p) => p.id == id).firstOrNull;
}
