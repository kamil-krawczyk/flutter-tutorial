import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../wspolne/aplikacja.dart';

/// Ile zadań chcesz dziś zrobić. Na razie wartość stała.
final celProvider = Provider<int>((ref) => 5);

void main() {
  runApp(const ProviderScope(child: AplikacjaPrzykladu(ekran: EkranCelu())));
}

class EkranCelu extends ConsumerWidget {
  const EkranCelu({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cel = ref.watch(celProvider);
    return Scaffold(
      appBar: AppBar(title: Text(context.l10n.refTytul)),
      body: Center(
        child: Text(
          context.l10n.refCel(cel),
          style: Theme.of(context).textTheme.headlineMedium,
        ),
      ),
    );
  }
}
