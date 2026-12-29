import 'package:material_ui/material_ui.dart';

import '../domena/model.dart';
import '../domena/repozytoria.dart';
import '../wspolne/rama.dart';

/// Błąd jako zdanie dla użytkownika, zawsze z ARB. Treść od serwera
/// (`detail`) jest po polsku i dla programisty: trafia tylko do logu.
String opisBledu(BuildContext context, Object blad) => switch (blad) {
  NiepoprawneDane() => context.l10n.bladNiepoprawneDane,
  OstatniWlasciciel() => context.l10n.czlonkowieOstatniWlasciciel,
  ApiException(upgradeRequired: true) => context.l10n.bladZaStaraWersja,
  ApiException(status: 401) => context.l10n.bladSesjaWygasla,
  ApiException(status: 403) => context.l10n.bladBrakUprawnien,
  ApiException(status: 404) => context.l10n.bladNieZnaleziono,
  ApiException(status: 429) => context.l10n.bladZaDuzoZapytan,
  ApiException(:final status) when status >= 500 => context.l10n.bladSerwera,
  ApiException(:final status) => context.l10n.serwerBladOdpowiedzi(status),
  _ => context.l10n.serwerBrakPolaczenia,
};

/// SnackBar z opisem błędu. Szczegóły z serwera, z identyfikatorem
/// żądania, idą do logu: po nim znajdziesz wpis w logu serwera.
void pokazBlad(BuildContext context, Exception blad) {
  if (blad case ApiException(:final problem)) debugPrint('API: $problem');
  ScaffoldMessenger.of(context)
      .showSnackBar(SnackBar(content: Text(opisBledu(context, blad))));
}

/// Wykonuje akcję; gdy się nie uda, pokazuje SnackBar z opisem błędu.
Future<void> zapisz(BuildContext context, Future<void> Function() akcja) async {
  try {
    await akcja();
  } on Exception catch (blad) {
    if (!context.mounted) return;
    pokazBlad(context, blad);
  }
}

/// Błąd ładowania z przyciskiem ponowienia.
class WidokBledu extends StatelessWidget {
  const WidokBledu({
    super.key,
    required this.tytul,
    required this.blad,
    required this.onPonow,
  });

  final String tytul;
  final Object blad;
  final VoidCallback onPonow;

  @override
  Widget build(BuildContext context) {
    final motyw = Theme.of(context);
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.cloud_off, size: 48, color: motyw.colorScheme.error),
          const SizedBox(height: 16),
          Text(tytul, style: motyw.textTheme.titleMedium),
          const SizedBox(height: 8),
          Text(opisBledu(context, blad)),
          const SizedBox(height: 16),
          FilledButton.tonal(
            onPressed: onPonow,
            child: Text(context.l10n.sprobujPonownie),
          ),
        ],
      ),
    );
  }
}
