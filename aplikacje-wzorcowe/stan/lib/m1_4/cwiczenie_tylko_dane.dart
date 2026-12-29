import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../m1_2/zadanie.dart';
import '../m1_3/repozytorium.dart';
import '../m1_3/zadania_serwera.dart' show ponawiajBledySerwera;
import 'pamiec_podreczna.dart';
import 'repozytorium_szczegolow.dart';

/// Zapamiętuje tylko udane pobranie. Błąd znika razem z ostatnim słuchaczem.
final zadanieTylkoDaneProvider = FutureProvider.autoDispose
    .family<Zadanie, int>((ref, id) async {
      final zadanie = await ref.watch(repozytoriumProvider).pobierzZadanie(id);
      if (ref.mounted) ref.zachowajPrzez(const Duration(seconds: 30));
      return zadanie;
    }, retry: ponawiajBledySerwera);
