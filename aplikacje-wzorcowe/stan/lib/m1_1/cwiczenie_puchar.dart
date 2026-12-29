import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../wspolne/aplikacja.dart';
import 'postep.dart';

/// Puchar widoczny po osiągnięciu celu. Obserwuje tylko warunek postep >= 1.
class Puchar extends ConsumerWidget {
  const Puchar({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    debugPrint('build: Puchar');
    final osiagniety = ref.watch(postepProvider.select((p) => p >= 1));
    if (!osiagniety) return const SizedBox.shrink();
    return Icon(
      Icons.emoji_events,
      size: 48,
      color: Theme.of(context).colorScheme.primary,
      semanticLabel: context.l10n.refCelOsiagniety,
    );
  }
}
