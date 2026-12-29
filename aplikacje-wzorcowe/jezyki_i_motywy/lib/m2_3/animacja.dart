import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../m1_4/jezyk.dart';
import '../m1_4/preferencje.dart';
import '../m2_2/statusy.dart';
import '../wspolne/aplikacja.dart';
import '../wspolne/tokeny.dart';
import 'aplikacja_motywu.dart';
import 'tryb_motywu.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final preferencje = await SharedPreferencesWithCache.create(
    cacheOptions: const SharedPreferencesWithCacheOptions(
      // Każde ustawienie czytane przez providery musi być na liście.
      allowList: {WybranyJezyk.klucz, WybranyMotyw.klucz},
    ),
  );
  runApp(
    ProviderScope(
      overrides: [preferencjeProvider.overrideWithValue(preferencje)],
      child: const AplikacjaMotywu(ekran: EkranAnimacji()),
    ),
  );
}

/// Przełącznik trybu motywu nad kartami projektów z modułu 2.2.
class EkranAnimacji extends ConsumerWidget {
  const EkranAnimacji({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final wymiary = context.wymiary;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.animacjaTytul)),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: EdgeInsets.all(wymiary.odstepDuzy),
            child: SegmentedButton<ThemeMode>(
              segments: [
                ButtonSegment(
                  value: ThemeMode.light,
                  icon: const Icon(Icons.light_mode),
                  label: Text(l10n.animacjaJasny),
                ),
                ButtonSegment(
                  value: ThemeMode.dark,
                  icon: const Icon(Icons.dark_mode),
                  label: Text(l10n.animacjaCiemny),
                ),
                ButtonSegment(
                  value: ThemeMode.system,
                  icon: const Icon(Icons.brightness_auto),
                  label: Text(l10n.animacjaSystem),
                ),
              ],
              selected: {ref.watch(wybranyMotywProvider)},
              onSelectionChanged: (wybor) =>
                  ref.read(wybranyMotywProvider.notifier).ustaw(wybor.single),
            ),
          ),
          if (MediaQuery.disableAnimationsOf(context))
            Padding(
              padding: EdgeInsets.symmetric(horizontal: wymiary.odstepDuzy),
              child: Text(l10n.animacjaBezAnimacji),
            ),
          const Expanded(child: ListaProjektow()),
        ],
      ),
    );
  }
}
