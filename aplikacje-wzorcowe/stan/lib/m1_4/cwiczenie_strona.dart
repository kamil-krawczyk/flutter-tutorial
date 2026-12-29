import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../m1_2/zadanie.dart';
import '../m1_3/repozytorium.dart';

/// Dwa parametry w jednym argumencie: rekord ma == porównujące pola.
typedef Strona = ({int od, int ile});

final stronaZadanProvider = FutureProvider.autoDispose
    .family<List<Zadanie>, Strona>((ref, strona) async {
      final wszystkie = await ref.watch(repozytoriumProvider).pobierz();
      return wszystkie.skip(strona.od).take(strona.ile).toList();
    });
