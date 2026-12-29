import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../domena/model.dart';
import '../../domena/repozytoria.dart';
import '../../wspolne/klasa_szerokosci.dart';
import '../../wspolne/rama.dart';
import '../../wspolne/tokeny.dart';
import '../komunikaty.dart';
import '../projekty/projekty.dart';
import 'kanal_projektu.dart';
import 'szczegoly_zadania.dart';
import 'zadania_projektu.dart';

class EkranZadan extends ConsumerWidget {
  const EkranZadan({super.key, required this.projektId, this.zadanieId});

  final int projektId;

  /// Otwarte zadanie z adresu (`?zadanie=7`); null: żadne.
  final int? zadanieId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Adres niesie tylko id: nazwę i rolę bierzemy z listy projektów.
    return switch (ref.watch(projektProvider(projektId))) {
      AsyncValue(:final value, hasValue: true) when value != null => WidokZadan(
        projekt: value,
        zadanieId: zadanieId,
      ),
      AsyncValue(hasValue: true) => Scaffold(
        appBar: AppBar(),
        body: Center(child: Text(context.l10n.zadaniaBrakProjektu)),
      ),
      AsyncError(:final error, isLoading: false) => Scaffold(
        appBar: AppBar(),
        body: WidokBledu(
          tytul: context.l10n.projektyBlad,
          blad: error,
          onPonow: () => ref.invalidate(projektyProvider),
        ),
      ),
      _ => Scaffold(
        appBar: AppBar(),
        body: const Center(child: CircularProgressIndicator()),
      ),
    };
  }
}

/// Zadania projektu, gdy projekt jest już znany. Na szerokim oknie lista
/// i szczegóły stoją obok siebie, na węższym otwarte zadanie zastępuje
/// listę. O układzie decyduje szerokość, o otwartym zadaniu adres.
class WidokZadan extends ConsumerWidget {
  const WidokZadan({super.key, required this.projekt, this.zadanieId});

  final Project projekt;
  final int? zadanieId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final zadania = ref.watch(zadaniaProjektuProvider(projekt.id));
    final synchronizacja = synchronizacjaProvider(projekt.id);
    final stanSynchronizacji = ref.watch(synchronizacja);
    // Konflikty rozwiązała już synchronizacja (wygrywają pola zmienione
    // tutaj); użytkownik powinien jednak wiedzieć, że coś nadpisał.
    ref.listen(synchronizacja, (_, stan) {
      if (stan case AsyncData(value: (:final konflikty, wyslane: _))
          when konflikty.isNotEmpty) {
        for (final konflikt in konflikty) {
          debugPrint('Synchronizacja: $konflikt');
        }
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(context.l10n.zadaniaKonflikty)));
      }
    });
    final mozeEdytowac = projekt.role.includes(ProjectRole.editor);
    final szeroki = klasaOkna(context) == KlasaSzerokosci.szeroka;
    final lista = Column(
      children: [
        if (mozeEdytowac)
          Padding(
            padding: const EdgeInsets.all(16),
            child: PoleNowegoZadania(projektId: projekt.id),
          ),
        PasekSynchronizacji(projektId: projekt.id),
        Expanded(
          child: switch ((zadania, stanSynchronizacji)) {
            // Kopia z serwera albo choć zadania dodane bez sieci.
            (AsyncValue(:final value?), _)
                when value.pobrana || value.zadania.isNotEmpty =>
              ListaZadan(
                projektId: projekt.id,
                kopia: value,
                mozeEdytowac: mozeEdytowac,
                wybraneId: zadanieId,
              ),
            // Pustej kopii nie pobrano, bo synchronizacja się nie udała.
            (_, AsyncError(:final error, isLoading: false)) => WidokBledu(
              tytul: context.l10n.zadaniaBlad,
              blad: error,
              onPonow: () => ref.read(synchronizacja.notifier).synchronizuj(),
            ),
            _ => const Center(child: CircularProgressIndicator()),
          },
        ),
      ],
    );
    Widget szczegoly(int id) => SzczegolyZadania(
      projektId: projekt.id,
      zadanieId: id,
      mozeEdytowac: mozeEdytowac,
    );
    return Scaffold(
      appBar: AppBar(
        // Wąskie okno z otwartym zadaniem: strzałka wraca do listy. Bez niej
        // AppBar sam pokazałby powrót do projektów.
        leading: !szeroki && zadanieId != null
            ? BackButton(onPressed: () => context.go('/projekty/${projekt.id}'))
            : null,
        title: Text(projekt.name),
        actions: [
          IkonaKanalu(projektId: projekt.id),
          IconButton(
            tooltip: context.l10n.zadaniaSynchronizuj,
            icon: const Icon(Icons.sync),
            onPressed: () => ref.read(synchronizacja.notifier).synchronizuj(),
          ),
          IconButton(
            tooltip: context.l10n.czlonkowieTytul,
            icon: const Icon(Icons.group_outlined),
            onPressed: () => context.go('/projekty/${projekt.id}/czlonkowie'),
          ),
          IconButton(
            tooltip: context.l10n.ustawieniaTytul,
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => context.push('/ustawienia'),
          ),
        ],
      ),
      body: switch ((szeroki, zadanieId)) {
        (true, _) => Row(
          children: [
            SizedBox(width: 420, child: lista),
            const VerticalDivider(width: 1),
            Expanded(
              child: switch (zadanieId) {
                final id? => szczegoly(id),
                null => Center(child: Text(context.l10n.szczegolyWybierz)),
              },
            ),
          ],
        ),
        (false, final id?) => szczegoly(id),
        (false, null) => Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: lista,
          ),
        ),
      },
    );
  }
}

/// Czy zmiany innych docierają na bieżąco. Oglądając ten widget, ekran
/// utrzymuje kanał na żywo otwarty.
class IkonaKanalu extends ConsumerWidget {
  const IkonaKanalu({super.key, required this.projektId});

  final int projektId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final statusy = context.statusy;
    final (ikona, opis, kolor) = switch (ref.watch(
      kanalProjektuProvider(projektId),
    )) {
      AsyncData(value: StanKanalu.polaczony) => (
        Icons.cloud_done_outlined,
        context.l10n.zadaniaNaZywo,
        statusy.sukces.kolor,
      ),
      // Koniec dostępu, sesji albo wersji: zaraz zniknie cały ekran.
      AsyncData(value: StanKanalu.zakonczony) => (null, null, null),
      // Łączenie, ponowna próba po zerwaniu albo błąd.
      _ => (
        Icons.cloud_off_outlined,
        context.l10n.zadaniaBezPolaczenia,
        statusy.ostrzezenie.kolor,
      ),
    };
    if (ikona == null) return const SizedBox.shrink();
    return Tooltip(
      message: opis,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8),
        child: Icon(ikona, color: kolor),
      ),
    );
  }
}

/// Pasek pod polem: synchronizacja w toku albo brak połączenia i liczba
/// zmian, które czekają na wysłanie.
class PasekSynchronizacji extends ConsumerWidget {
  const PasekSynchronizacji({super.key, required this.projektId});

  final int projektId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final synchronizacja = ref.watch(synchronizacjaProvider(projektId));
    final oczekujace = ref.watch(
      zadaniaProjektuProvider(projektId)
          .select((kopia) => kopia.value?.oczekujace ?? 0),
    );
    if (synchronizacja.isLoading) return const LinearProgressIndicator();
    if (synchronizacja case AsyncError(:final error)) {
      final motyw = Theme.of(context);
      return ListTile(
        leading: Icon(Icons.cloud_off, color: motyw.colorScheme.error),
        title: Text(opisBledu(context, error)),
        subtitle: Text(context.l10n.zadaniaOczekujace(oczekujace)),
        trailing: TextButton(
          onPressed: () => ref
              .read(synchronizacjaProvider(projektId).notifier)
              .synchronizuj(),
          child: Text(context.l10n.zadaniaSynchronizuj),
        ),
      );
    }
    return const SizedBox.shrink();
  }
}

class ListaZadan extends StatelessWidget {
  const ListaZadan({
    super.key,
    required this.projektId,
    required this.kopia,
    required this.mozeEdytowac,
    this.wybraneId,
  });

  final int projektId;
  final KopiaZadan kopia;
  final bool mozeEdytowac;
  final int? wybraneId;

  @override
  Widget build(BuildContext context) {
    if (kopia.zadania.isEmpty) {
      return Center(child: Text(context.l10n.zadaniaPusto));
    }
    return ListView(
      children: [
        for (final zadanie in kopia.zadania)
          WierszZadania(
            key: ValueKey(zadanie.id),
            projektId: projektId,
            zadanie: zadanie,
            niewyslane: kopia.niewyslane.contains(zadanie.id),
            mozeEdytowac: mozeEdytowac,
            wybrane: zadanie.id == wybraneId,
          ),
      ],
    );
  }
}

class WierszZadania extends ConsumerWidget {
  const WierszZadania({
    super.key,
    required this.projektId,
    required this.zadanie,
    required this.niewyslane,
    required this.mozeEdytowac,
    this.wybrane = false,
  });

  final int projektId;
  final Task zadanie;

  /// Zmiana tego zadania czeka na wysłanie.
  final bool niewyslane;
  final bool mozeEdytowac;

  /// Otwarte w szczegółach: wiersz wyróżniony.
  final bool wybrane;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ZadaniaProjektu notifier() =>
        ref.read(zadaniaProjektuProvider(projektId).notifier);
    return CheckboxListTile(
      controlAffinity: ListTileControlAffinity.leading,
      value: zadanie.done,
      title: Text(zadanie.title),
      subtitle: niewyslane
          ? Text(
              context.l10n.zadaniaNiewyslane,
              style: TextStyle(color: context.statusy.ostrzezenie.kolor),
            )
          : null,
      // Tło wybranego wiersza daje listTileTheme w motywie.
      selected: wybrane,
      // Bez prawa edycji: pole wyłączone (null), przycisku usuwania brak.
      onChanged: mozeEdytowac
          ? (_) => zapisz(context, () => notifier().przelacz(zadanie))
          : null,
      secondary: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (mozeEdytowac)
            IconButton(
              tooltip: context.l10n.zadaniaUsun,
              icon: const Icon(Icons.delete_outline),
              onPressed: () => zapisz(context, () => notifier().usun(zadanie)),
            ),
          // Szczegóły także dla przeglądającego: adres zmienia się,
          // ekran zostaje ten sam.
          IconButton(
            tooltip: context.l10n.szczegolyOtworz,
            icon: const Icon(Icons.chevron_right),
            onPressed: () =>
                context.go('/projekty/$projektId?zadanie=${zadanie.id}'),
          ),
        ],
      ),
    );
  }
}

/// Pole nowego zadania. Na czas zapisu przycisk jest wyłączony.
class PoleNowegoZadania extends ConsumerStatefulWidget {
  const PoleNowegoZadania({super.key, required this.projektId});

  final int projektId;

  @override
  ConsumerState<PoleNowegoZadania> createState() => _PoleNowegoZadaniaState();
}

class _PoleNowegoZadaniaState extends ConsumerState<PoleNowegoZadania> {
  final _kontroler = TextEditingController();
  var _trwa = false;
  var _tytulOdrzucony = false;

  @override
  void dispose() {
    _kontroler.dispose();
    super.dispose();
  }

  void _zmienionyTytul(String _) {
    if (_tytulOdrzucony) setState(() => _tytulOdrzucony = false);
  }

  Future<void> _dodaj() async {
    final tytul = _kontroler.text.trim();
    if (tytul.isEmpty || _trwa) return;
    setState(() => _trwa = true);
    try {
      await ref
          .read(zadaniaProjektuProvider(widget.projektId).notifier)
          .dodaj(tytul);
      if (mounted) _kontroler.clear();
    } on NiepoprawneDane catch (blad) {
      if (!mounted) return;
      if (blad.pola.contains('title')) {
        setState(() => _tytulOdrzucony = true);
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
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: TextField(
            controller: _kontroler,
            decoration: InputDecoration(
              labelText: context.l10n.zadaniaNowe,
              // Błąd walidacji przy polu, którego dotyczy.
              errorText: _tytulOdrzucony
                  ? context.l10n.zadaniaTytulNiepoprawny(maxTaskTitleLength)
                  : null,
            ),
            onChanged: _zmienionyTytul,
            onSubmitted: (_) => _dodaj(),
          ),
        ),
        const SizedBox(width: 8),
        FilledButton.icon(
          onPressed: _trwa ? null : _dodaj,
          icon: const Icon(Icons.add),
          label: Text(context.l10n.zadaniaDodaj),
        ),
      ],
    );
  }
}
