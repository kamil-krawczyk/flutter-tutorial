import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../m1_2/zadanie.dart';
import '../m1_3/repozytorium.dart';
import 'repozytorium_szczegolow.dart';

/// Jedno zadanie z serwera. Rodzina: osobny provider dla każdego id.
final zadanieProvider = FutureProvider.family<Zadanie, int>((ref, id) {
  debugPrint('zadanieProvider($id): pobieram');
  return ref.watch(repozytoriumProvider).pobierzZadanie(id);
});
