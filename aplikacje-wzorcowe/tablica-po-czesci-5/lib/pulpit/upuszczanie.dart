import 'package:desktop_drop/desktop_drop.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:taskboard_shared/taskboard_shared.dart' show TaskboardApi;

import '../dane/api.dart';
import '../domena/model.dart';
import '../ui/komunikaty.dart';
import '../ui/nawigacja/adres_ekranu.dart';
import '../ui/projekty/projekty.dart';
import '../ui/zadania/zalaczniki.dart';
import '../wspolne/rama.dart';

/// Największy plik, jaki przyjmie serwer z domyślnym MAX_BODY_BYTES.
/// Formularz multipart jest o kilkaset bajtów większy od pliku.
const najwiekszyZalacznik = 10 * 1024 * 1024 - 1024;

/// Plik większy niż [najwiekszyZalacznik]: nie ma sensu go czytać i wysyłać.
class ZaDuzyPlik implements Exception {
  const ZaDuzyPlik(this.nazwa);

  final String nazwa;
}

/// Wysyła upuszczone pliki jako załączniki zadania [zadanieId], po kolei.
/// Katalogi pomija. Zwraca liczbę wysłanych plików; pierwszy błąd przerywa
/// wysyłanie i leci dalej.
Future<int> dolaczPliki(
  TaskboardApi api,
  int zadanieId,
  List<DropItem> pliki,
) async {
  var wyslane = 0;
  for (final plik in pliki) {
    if (plik is DropItemDirectory) continue;
    if (await plik.length() > najwiekszyZalacznik) throw ZaDuzyPlik(plik.name);
    await api.uploadAttachment(zadanieId, plik.name, await plik.readAsBytes());
    wyslane++;
  }
  return wyslane;
}

/// Pliki przeciągnięte na okno z otwartym zadaniem trafiają na serwer jako
/// jego załączniki. Cel działa tylko z prawem edycji projektu.
class UpuszczanieZalacznikow extends ConsumerStatefulWidget {
  const UpuszczanieZalacznikow({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<UpuszczanieZalacznikow> createState() =>
      _UpuszczanieZalacznikowState();
}

class _UpuszczanieZalacznikowState
    extends ConsumerState<UpuszczanieZalacznikow> {
  var _nadOknem = false;

  Future<void> _upusc(int zadanieId, DropDoneDetails szczegoly) async {
    final l10n = context.l10n;
    final komunikaty = ScaffoldMessenger.of(context);
    String komunikat;
    if (zadanieId < 0) {
      // Zadanie z kopii, którego serwer jeszcze nie zna (Riverpod 2.5).
      komunikat = l10n.pulpitNiewyslane;
    } else {
      try {
        final wyslane = await dolaczPliki(
          ref.read(apiProvider),
          zadanieId,
          szczegoly.files,
        );
        komunikat = l10n.pulpitDolaczono(wyslane);
      } on Exception catch (blad) {
        if (!mounted) return;
        komunikat = switch (blad) {
          // Typ pliku serwer rozpoznaje po zawartości, nie po nazwie.
          ApiException(status: 415) => l10n.pulpitZlyTyp,
          ApiException(status: 413) || ZaDuzyPlik() => l10n.pulpitZaDuzy,
          _ => opisBledu(context, blad),
        };
      }
      ref.invalidate(zalacznikiProvider(zadanieId));
    }
    // Wynik nowego upuszczenia zastępuje poprzedni komunikat.
    komunikaty
      ..removeCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(komunikat)));
  }

  @override
  Widget build(BuildContext context) {
    final adres = ref.watch(adresEkranuProvider);
    final projekt = projektZAdresu(adres);
    final zadanie = zadanieZAdresu(adres);
    final rola = projekt == null
        ? null
        : ref.watch(projektProvider(projekt)).value?.role;
    final motyw = Theme.of(context);
    return DropTarget(
      enable: zadanie != null && (rola?.includes(ProjectRole.editor) ?? false),
      onDragEntered: (_) => setState(() => _nadOknem = true),
      onDragExited: (_) => setState(() => _nadOknem = false),
      onDragDone: (szczegoly) => _upusc(zadanie!, szczegoly),
      child: Stack(
        fit: StackFit.expand,
        children: [
          widget.child,
          if (_nadOknem)
            IgnorePointer(
              child: ColoredBox(
                color: motyw.colorScheme.primary.withValues(alpha: 0.12),
                child: Center(
                  child: Text(
                    context.l10n.pulpitUpusc,
                    style: motyw.textTheme.headlineSmall,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
