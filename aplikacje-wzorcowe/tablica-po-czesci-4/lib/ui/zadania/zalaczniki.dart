import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../dane/api.dart';
import '../../domena/model.dart';
import '../../wspolne/rama.dart';

part 'zalaczniki.g.dart';

/// Załączniki zadania z serwera. Zadanie, które nie dotarło jeszcze na
/// serwer (ujemne id), nie ma ich na pewno.
@riverpod
Future<List<Attachment>> zalaczniki(Ref ref, int zadanieId) async =>
    zadanieId < 0
    ? const []
    : ref.watch(apiProvider).listAttachments(zadanieId);

/// Lista załączników w szczegółach zadania. Pusta lista, ładowanie i błąd
/// (np. brak sieci) nie zajmują miejsca: załączniki to dodatek do zadania.
class ZalacznikiZadania extends ConsumerWidget {
  const ZalacznikiZadania({super.key, required this.zadanieId});

  final int zadanieId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final zalaczniki = ref.watch(zalacznikiProvider(zadanieId)).value;
    if (zalaczniki == null || zalaczniki.isEmpty) return const SizedBox();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ListTile(title: Text(context.l10n.pulpitZalaczniki)),
        for (final zalacznik in zalaczniki)
          ListTile(
            leading: Icon(
              zalacznik.contentType.startsWith('image/')
                  ? Icons.image_outlined
                  : Icons.description_outlined,
            ),
            title: Text(zalacznik.name),
            subtitle: Text(
              context.l10n.pulpitRozmiar((zalacznik.size / 1024).ceil()),
            ),
          ),
      ],
    );
  }
}
