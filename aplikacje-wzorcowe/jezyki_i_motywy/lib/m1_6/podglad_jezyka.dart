import 'package:material_ui/material_ui.dart';

/// Fragment ekranu w innym języku, jak Localizations.override, ale bez
/// zmiany języka całej strony (atrybutu `lang` elementu `<html>` na webie).
class PodgladJezyka extends StatelessWidget {
  const PodgladJezyka({super.key, required this.jezyk, required this.child});

  final Locale jezyk;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Localizations.override(
      context: context,
      locale: jezyk,
      child: _JezykStrony(
        jezykStrony: Localizations.localeOf(context),
        child: child,
      ),
    );
  }
}

/// Zgłasza silnikowi język strony po każdym wczytaniu podglądu, bo
/// Localizations podglądu zgłosił przed chwilą swój.
class _JezykStrony extends StatefulWidget {
  const _JezykStrony({required this.jezykStrony, required this.child});

  final Locale jezykStrony;
  final Widget child;

  @override
  State<_JezykStrony> createState() => _JezykStronyState();
}

class _JezykStronyState extends State<_JezykStrony> {
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Zależność od Localizations podglądu: wywołanie po każdym wczytaniu.
    Localizations.localeOf(context);
    _zglos();
  }

  @override
  void didUpdateWidget(_JezykStrony stary) {
    super.didUpdateWidget(stary);
    _zglos();
  }

  void _zglos() {
    WidgetsBinding.instance.platformDispatcher.setApplicationLocale(
      widget.jezykStrony,
    );
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
