import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../m1_2/notatnik.dart';
import '../wspolne/aplikacja.dart';
import 'statystyki.dart';

part 'pasek_stanu.g.dart';

/// Statystyki bieżącej notatki, liczone w C w osobnym isolate'cie.
/// Null, gdy nic nie jest otwarte.
@riverpod
Future<Statystyki?> statystykiNotatki(Ref ref) async {
  final tekst = ref.watch(notatnikProvider.select((s) => s.biezaca?.tekst));
  if (tekst == null) return null;
  // Przy pisaniu tekst zmienia się co chwilę: liczymy dopiero po przerwie.
  await Future<void>.delayed(const Duration(milliseconds: 300));
  if (!ref.mounted) return null; // w międzyczasie przyszedł nowszy tekst
  return policzWTle(tekst);
}

/// Pasek pod notatnikiem z liczbą słów i linii bieżącej notatki.
class PasekStanu extends ConsumerWidget {
  const PasekStanu({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final motyw = Theme.of(context);
    // Podczas liczenia value to poprzedni wynik, więc pasek nie miga.
    final statystyki = ref.watch(statystykiNotatkiProvider).value;
    return Material(
      color: motyw.colorScheme.surfaceContainer,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        child: Text(
          statystyki == null
              ? ''
              : context.l10n.ffiPasek(statystyki.slowa, statystyki.linie),
          style: motyw.textTheme.bodySmall,
        ),
      ),
    );
  }
}

/// Ekran z paskiem stanu na dole.
class ZPaskiemStanu extends StatelessWidget {
  const ZPaskiemStanu({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(child: child),
        const PasekStanu(),
      ],
    );
  }
}
