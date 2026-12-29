import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'zadania_serwera.dart';

/// Ile zadań z serwera zostało do zrobienia. Czeka na listę przez .future.
final pozostaloSerweraProvider = FutureProvider<int>((ref) async {
  final zadania = await ref.watch(zadaniaSerweraProvider.future);
  return zadania.where((z) => !z.zrobione).length;
});
