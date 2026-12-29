import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../dane/repozytoria_api.dart';
import '../../domena/model.dart';
import '../../sesja/sesja.dart';

part 'projekty.g.dart';

/// Projekty zalogowanego użytkownika.
@riverpod
Future<List<Project>> projekty(Ref ref) {
  // Inny użytkownik ma inne projekty: zmiana sesji przelicza listę.
  ref.watch(sesjaProvider);
  return ref.watch(repozytoriumProjektowProvider).pobierzProjekty();
}

/// Jeden projekt z listy albo null, gdy go nie ma (lub nie masz dostępu).
@riverpod
Future<Project?> projekt(Ref ref, int id) async {
  final projekty = await ref.watch(projektyProvider.future);
  return projekty.where((p) => p.id == id).firstOrNull;
}
