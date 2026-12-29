import 'dart:ui_web' as ui_web;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:web/web.dart' as web;

import '../wspolne/aplikacja.dart';

void main() {
  runApp(const ProviderScope(child: AplikacjaPrzykladu(ekran: EkranFilmu())));
}

/// Film z zasobów aplikacji (pubspec.yaml, sekcja assets).
const zasobFilmu = 'assets/wideo/zupa-dyniowa.webm';

/// Element <video> z kontrolkami przeglądarki.
class Film extends StatelessWidget {
  const Film({super.key});

  @override
  Widget build(BuildContext context) {
    return HtmlElementView.fromTagName(
      tagName: 'video',
      onElementCreated: (element) {
        final video = element as web.HTMLVideoElement;
        video
          ..src = ui_web.assetManager.getAssetUrl(zasobFilmu)
          ..controls = true
          ..style.width = '100%'
          ..style.height = '100%';
      },
    );
  }
}

/// Niewidoczny element HTML pod widżetem Fluttera, który leży nad innym
/// elementem HTML. Kliknięcie trafia w osłonę, a nie w element pod spodem.
class Oslona extends StatelessWidget {
  const Oslona({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Positioned.fill(
          child: HtmlElementView.fromTagName(tagName: 'div', isVisible: false),
        ),
        child,
      ],
    );
  }
}

/// Film z przyciskiem Fluttera w rogu i przełącznikiem osłony.
class EkranFilmu extends StatefulWidget {
  const EkranFilmu({super.key});

  @override
  State<EkranFilmu> createState() => _EkranFilmuState();
}

class _EkranFilmuState extends State<EkranFilmu> {
  var _ulubiony = false;
  var _oslona = true;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final przycisk = IconButton.filledTonal(
      tooltip: l10n.osadzanieUlubione,
      isSelected: _ulubiony,
      icon: const Icon(Icons.favorite_border),
      selectedIcon: const Icon(Icons.favorite),
      onPressed: () => setState(() => _ulubiony = !_ulubiony),
    );
    return Scaffold(
      appBar: AppBar(title: Text(l10n.osadzanieFilmTytul)),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AspectRatio(
                aspectRatio: 16 / 9,
                child: Stack(
                  children: [
                    const Positioned.fill(child: Film()),
                    Positioned(
                      top: 8,
                      right: 8,
                      child: _oslona ? Oslona(child: przycisk) : przycisk,
                    ),
                  ],
                ),
              ),
              SwitchListTile(
                title: Text(l10n.osadzanieOslona),
                value: _oslona,
                onChanged: (wartosc) => setState(() => _oslona = wartosc),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
