import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'zadania.dart';

/// Część zrobionych zadań, od 0 do 1. Pusta lista daje 0.
final postepListyProvider = Provider<double>((ref) {
  final zadania = ref.watch(zadaniaProvider);
  if (zadania.isEmpty) return 0;
  return zadania.where((z) => z.zrobione).length / zadania.length;
});

/// Pasek postępu listy. Przy pustej liście nie pokazuje niczego.
class PasekPostepuListy extends ConsumerWidget {
  const PasekPostepuListy({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pusta = ref.watch(zadaniaProvider.select((z) => z.isEmpty));
    if (pusta) return const SizedBox.shrink();
    return LinearProgressIndicator(value: ref.watch(postepListyProvider));
  }
}
