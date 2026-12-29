import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../m1_2/zadanie.dart';
import '../m1_3/repozytorium.dart';
import 'repozytorium_szczegolow.dart';

/// Jak zadanieProvider, ale sprzątany, gdy nikt go już nie obserwuje.
/// Wypisuje każde zdarzenie cyklu życia.
final zadanieSprzataneProvider = FutureProvider.autoDispose
    .family<Zadanie, int>((ref, id) {
      debugPrint('zadanie $id: pobieram');
      ref.onCancel(() => debugPrint('zadanie $id: onCancel'));
      ref.onResume(() => debugPrint('zadanie $id: onResume'));
      ref.onDispose(() => debugPrint('zadanie $id: onDispose'));
      return ref.watch(repozytoriumProvider).pobierzZadanie(id);
    });
