import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../sesja/sesja.dart';
import 'przegladarka.dart';

/// Rama aplikacji webowej dla `MaterialApp.router(builder:)`, tak jak
/// rama desktopu (lib/pulpit/rama.dart): język w adresie strony i ochrona
/// lokalnej kopii przed usunięciem przez przeglądarkę.
Widget ramaWeb(BuildContext context, Widget? child) => RamaWeb(child: child!);

class RamaWeb extends ConsumerStatefulWidget {
  const RamaWeb({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<RamaWeb> createState() => _RamaWebState();
}

class _RamaWebState extends ConsumerState<RamaWeb> {
  var _chronione = false;

  @override
  void initState() {
    super.initState();
    // Kopia projektów powstaje po zalogowaniu (Riverpod 2.5). Wtedy
    // prosimy o trwałe dane, raz na uruchomienie.
    ref.listenManual(sesjaProvider, (_, sesja) {
      if (sesja.value is Zalogowany && !_chronione) {
        _chronione = true;
        unawaited(chronDane());
      }
    }, fireImmediately: true);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Pierwszy raz i po każdej zmianie języka: kod języka w adresie.
    ustawJezykAdresu(Localizations.localeOf(context).languageCode);
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
