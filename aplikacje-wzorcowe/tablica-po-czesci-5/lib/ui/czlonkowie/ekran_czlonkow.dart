import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../domena/model.dart';
import '../../domena/repozytoria.dart';
import '../../sesja/sesja.dart';
import '../../wspolne/rama.dart';
import '../komunikaty.dart';
import '../projekty/projekty.dart';
import 'czlonkowie.dart';

/// Członkowie projektu. Zmieniać ich może tylko właściciel; pozostali
/// widzą samą listę.
class EkranCzlonkow extends ConsumerWidget {
  const EkranCzlonkow({super.key, required this.projektId});

  final int projektId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final czlonkowie = ref.watch(czlonkowieProvider(projektId));
    final wlasciciel =
        ref.watch(projektProvider(projektId)).value?.role == ProjectRole.owner;
    final ja = switch (ref.watch(sesjaProvider).value) {
      Zalogowany(:final email) => email,
      _ => null,
    };
    return Scaffold(
      appBar: AppBar(title: Text(context.l10n.czlonkowieTytul)),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 600),
          child: Column(
            children: [
              if (wlasciciel)
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: FormularzCzlonka(projektId: projektId),
                ),
              if (czlonkowie.isLoading && czlonkowie.hasValue)
                const LinearProgressIndicator(),
              Expanded(
                child: switch (czlonkowie) {
                  AsyncValue(:final value?) => ListView(
                    children: [
                      for (final czlonek in value)
                        ListTile(
                          key: ValueKey(czlonek.userId),
                          leading: const Icon(Icons.person_outline),
                          title: Text(
                            czlonek.email == ja
                                ? context.l10n.czlonkowieTy(
                                    izoluj(czlonek.email),
                                  )
                                : czlonek.email,
                          ),
                          subtitle: Text(
                            context.l10n.projektyRola(czlonek.role.name),
                          ),
                          // Siebie właściciel nie usuwa: zostałby bez
                          // dostępu do projektu, którym zarządza.
                          trailing: wlasciciel && czlonek.email != ja
                              ? IconButton(
                                  tooltip: context.l10n.czlonkowieUsun,
                                  icon: const Icon(
                                    Icons.person_remove_outlined,
                                  ),
                                  onPressed: () => zapisz(
                                    context,
                                    () => ref
                                        .read(
                                          czlonkowieProvider(projektId)
                                              .notifier,
                                        )
                                        .usun(czlonek),
                                  ),
                                )
                              : null,
                        ),
                    ],
                  ),
                  AsyncError(:final error, isLoading: false) => WidokBledu(
                    tytul: context.l10n.czlonkowieBlad,
                    blad: error,
                    onPonow: () =>
                        ref.invalidate(czlonkowieProvider(projektId)),
                  ),
                  _ => const Center(child: CircularProgressIndicator()),
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Adres i rola nowego członka. Ten sam formularz zmienia rolę kogoś,
/// kto już jest w projekcie: serwer traktuje to jak ponowne dodanie.
class FormularzCzlonka extends ConsumerStatefulWidget {
  const FormularzCzlonka({super.key, required this.projektId});

  final int projektId;

  @override
  ConsumerState<FormularzCzlonka> createState() => _FormularzCzlonkaState();
}

class _FormularzCzlonkaState extends ConsumerState<FormularzCzlonka> {
  final _email = TextEditingController();
  var _rola = ProjectRole.editor;
  var _trwa = false;
  var _emailOdrzucony = false;

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _dodaj() async {
    final email = _email.text.trim();
    if (email.isEmpty || _trwa) return;
    setState(() => _trwa = true);
    try {
      await ref
          .read(czlonkowieProvider(widget.projektId).notifier)
          .ustaw(email, _rola);
      if (mounted) _email.clear();
    } on NiepoprawneDane catch (blad) {
      if (!mounted) return;
      if (blad.pola.contains('email')) {
        setState(() => _emailOdrzucony = true);
      } else {
        pokazBlad(context, blad);
      }
    } on Exception catch (blad) {
      if (mounted) pokazBlad(context, blad);
    } finally {
      if (mounted) setState(() => _trwa = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: _email,
          keyboardType: TextInputType.emailAddress,
          decoration: InputDecoration(
            labelText: context.l10n.czlonkowieEmail,
            errorText: _emailOdrzucony
                ? context.l10n.czlonkowieBrakKonta
                : null,
          ),
          onChanged: (_) {
            if (_emailOdrzucony) setState(() => _emailOdrzucony = false);
          },
          onSubmitted: (_) => _dodaj(),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: SegmentedButton<ProjectRole>(
                segments: [
                  for (final rola in ProjectRole.values)
                    ButtonSegment(
                      value: rola,
                      label: Text(context.l10n.projektyRola(rola.name)),
                    ),
                ],
                selected: {_rola},
                onSelectionChanged: (wybor) =>
                    setState(() => _rola = wybor.single),
              ),
            ),
            const SizedBox(width: 8),
            FilledButton.icon(
              onPressed: _trwa ? null : _dodaj,
              icon: const Icon(Icons.person_add_outlined),
              label: Text(context.l10n.czlonkowieDodaj),
            ),
          ],
        ),
      ],
    );
  }
}
