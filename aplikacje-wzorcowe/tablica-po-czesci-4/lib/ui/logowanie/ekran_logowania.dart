import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../domena/model.dart';
import '../../sesja/sesja.dart';
import '../../wspolne/rama.dart';
import '../komunikaty.dart';

class EkranLogowania extends ConsumerStatefulWidget {
  const EkranLogowania({super.key});

  @override
  ConsumerState<EkranLogowania> createState() => _EkranLogowaniaState();
}

class _EkranLogowaniaState extends ConsumerState<EkranLogowania> {
  final _email = TextEditingController();
  final _haslo = TextEditingController();
  var _trwa = false;

  @override
  void dispose() {
    _email.dispose();
    _haslo.dispose();
    super.dispose();
  }

  Future<void> _zaloguj() async {
    if (_trwa) return;
    setState(() => _trwa = true);
    try {
      await ref
          .read(sesjaProvider.notifier)
          .zaloguj(_email.text.trim(), _haslo.text);
      // Po udanym logowaniu router przekieruje do projektów, a ten ekran
      // zniknie z drzewa: dalej sprawdzamy mounted.
    } on Exception catch (blad) {
      if (!mounted) return;
      // 401 przy logowaniu to złe dane, a nie wygasła sesja.
      final komunikat = switch (blad) {
        ApiException(status: 401) => context.l10n.logowanieZleDane,
        _ => opisBledu(context, blad),
      };
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(komunikat)));
    } finally {
      if (mounted) setState(() => _trwa = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final motyw = Theme.of(context);
    final wygasla = ref.watch(sesjaProvider).value is SesjaWygasla;
    return Scaffold(
      appBar: AppBar(
        title: Text(context.l10n.logowanieTytul),
        actions: [
          IconButton(
            tooltip: context.l10n.ustawieniaTytul,
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => context.push('/ustawienia'),
          ),
          IconButton(
            tooltip: context.l10n.serwerTytul,
            icon: const Icon(Icons.dns_outlined),
            onPressed: () => context.go('/logowanie/serwer'),
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 360),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (wygasla) ...[
                Text(
                  context.l10n.bladSesjaWygasla,
                  style: motyw.textTheme.bodyLarge?.copyWith(
                    color: motyw.colorScheme.error,
                  ),
                ),
                const SizedBox(height: 16),
              ],
              TextField(
                controller: _email,
                decoration: InputDecoration(
                  labelText: context.l10n.logowanieEmail,
                ),
                keyboardType: TextInputType.emailAddress,
                autofocus: true,
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _haslo,
                decoration: InputDecoration(
                  labelText: context.l10n.logowanieHaslo,
                ),
                obscureText: true,
                onSubmitted: (_) => _zaloguj(),
              ),
              const SizedBox(height: 24),
              FilledButton(
                onPressed: _trwa ? null : _zaloguj,
                child: Text(context.l10n.logowanieZaloguj),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
