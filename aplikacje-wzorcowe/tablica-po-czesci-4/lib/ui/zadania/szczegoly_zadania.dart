import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../domena/model.dart';
import '../../domena/repozytoria.dart';
import '../../wspolne/rama.dart';
import '../komunikaty.dart';
import 'zadania_projektu.dart';
import 'zalaczniki.dart';

/// Szczegóły jednego zadania z kopii projektu: obok listy na szerokim
/// oknie, zamiast niej na wąskim. Edycja tylko z prawem edycji.
class SzczegolyZadania extends ConsumerWidget {
  const SzczegolyZadania({
    super.key,
    required this.projektId,
    required this.zadanieId,
    required this.mozeEdytowac,
  });

  final int projektId;
  final int zadanieId;
  final bool mozeEdytowac;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return switch (ref.watch(zadanieProvider(projektId, zadanieId))) {
      AsyncValue(:final value, hasValue: true) when value != null => _szczegoly(
        context,
        ref,
        value,
      ),
      // Kopia wczytana, a zadania w niej nie ma: usunięte albo zły adres.
      AsyncValue(hasValue: true) => Center(
        child: Text(context.l10n.szczegolyBrakZadania),
      ),
      AsyncError(:final error) => Center(
        child: Text(opisBledu(context, error)),
      ),
      _ => const Center(child: CircularProgressIndicator()),
    };
  }

  Widget _szczegoly(BuildContext context, WidgetRef ref, Task zadanie) {
    final motyw = Theme.of(context);
    final l10n = context.l10n;
    ZadaniaProjektu notifier() =>
        ref.read(zadaniaProjektuProvider(projektId).notifier);
    void zmien(TaskPatch zmiana) =>
        zapisz(context, () => notifier().zmien(zadanie, zmiana));
    final termin = zadanie.due;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        ListTile(
          title: Text(zadanie.title, style: motyw.textTheme.headlineSmall),
          trailing: mozeEdytowac
              ? IconButton(
                  tooltip: l10n.szczegolyZmienTytul,
                  icon: const Icon(Icons.edit_outlined),
                  onPressed: () => showDialog<void>(
                    context: context,
                    builder: (_) => DialogTytulu(
                      tytul: zadanie.title,
                      zapisz: (tytul) =>
                          notifier().zmien(zadanie, TaskPatch(title: tytul)),
                    ),
                  ),
                )
              : null,
        ),
        CheckboxListTile(
          controlAffinity: ListTileControlAffinity.leading,
          title: Text(l10n.szczegolyZrobione),
          value: zadanie.done,
          onChanged: mozeEdytowac
              ? (_) => zapisz(context, () => notifier().przelacz(zadanie))
              : null,
        ),
        ListTile(
          leading: const Icon(Icons.event_outlined),
          // Termin to dzień, zapisany jako północ UTC: formatujemy go
          // bez toLocal(), inaczej na zachód od Greenwich wyszedłby
          // dzień wcześniejszy.
          title: Text(
            termin == null
                ? l10n.szczegolyBezTerminu
                : l10n.szczegolyTermin(termin),
          ),
          trailing: mozeEdytowac
              ? Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      tooltip: l10n.szczegolyUstawTermin,
                      icon: const Icon(Icons.edit_calendar_outlined),
                      onPressed: () async {
                        final dzien = await wybierzTermin(context, termin);
                        if (dzien == null || !context.mounted) return;
                        zmien(TaskPatch(due: (value: dzien)));
                      },
                    ),
                    if (termin != null)
                      IconButton(
                        tooltip: l10n.szczegolyUsunTermin,
                        icon: const Icon(Icons.event_busy_outlined),
                        onPressed: () =>
                            zmien(const TaskPatch(due: (value: null))),
                      ),
                  ],
                )
              : null,
        ),
        ListTile(
          leading: const Icon(Icons.history),
          title: Text(l10n.szczegolyZmieniono(zadanie.updatedAt.toLocal())),
        ),
        ZalacznikiZadania(zadanieId: zadanie.id),
      ],
    );
  }
}

/// Kalendarz w języku aplikacji (bierze go z Localizations, jak
/// wszystko w material_ui). Wynik: wybrany dzień jako północ UTC.
Future<DateTime?> wybierzTermin(BuildContext context, DateTime? termin) async {
  final teraz = DateTime.now();
  final dzien = await showDatePicker(
    context: context,
    initialDate: termin == null
        ? teraz
        : DateTime(termin.year, termin.month, termin.day),
    firstDate: DateTime(2000),
    lastDate: DateTime(teraz.year + 10),
  );
  return dzien == null
      ? null
      : DateTime.utc(dzien.year, dzien.month, dzien.day);
}

/// Nowy tytuł zadania. Zamyka się dopiero po udanym zapisie; tytuł
/// odrzucony przez walidację zostaje w polu z komunikatem pod nim.
class DialogTytulu extends StatefulWidget {
  const DialogTytulu({
    super.key,
    required this.tytul,
    required this.zapisz,
    this.naglowek,
    this.przycisk,
  });

  final String tytul;
  final Future<void> Function(String tytul) zapisz;

  /// Nagłówek i napis przycisku; domyślnie „Zmień tytuł” i „Zapisz”.
  final String? naglowek;
  final String? przycisk;

  @override
  State<DialogTytulu> createState() => _DialogTytuluState();
}

class _DialogTytuluState extends State<DialogTytulu> {
  late final _kontroler = TextEditingController(text: widget.tytul);
  var _odrzucony = false;

  @override
  void dispose() {
    _kontroler.dispose();
    super.dispose();
  }

  Future<void> _zapisz() async {
    try {
      await widget.zapisz(_kontroler.text.trim());
      if (mounted) Navigator.of(context).pop();
    } on NiepoprawneDane {
      if (mounted) setState(() => _odrzucony = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return AlertDialog(
      title: Text(widget.naglowek ?? l10n.szczegolyZmienTytul),
      content: TextField(
        controller: _kontroler,
        autofocus: true,
        decoration: InputDecoration(
          labelText: l10n.szczegolyTytul,
          errorText: _odrzucony
              ? l10n.zadaniaTytulNiepoprawny(maxTaskTitleLength)
              : null,
        ),
        onSubmitted: (_) => _zapisz(),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.anuluj),
        ),
        FilledButton(
          onPressed: _zapisz,
          child: Text(widget.przycisk ?? l10n.zapisz),
        ),
      ],
    );
  }
}
