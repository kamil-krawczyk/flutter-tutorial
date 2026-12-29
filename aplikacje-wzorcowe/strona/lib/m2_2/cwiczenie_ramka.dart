import 'dart:js_interop';
import 'dart:ui_web' as ui_web;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:web/web.dart' as web;

import '../wspolne/aplikacja.dart';

const typRamki = 'ramka-notatki';

/// Fabryka widoku: element <iframe> z tekstem z creationParams.
/// srcdoc ma w package:web typ JSAny (napis albo TrustedHTML), stąd toJS.
web.HTMLElement ramka(int viewId, {Object? params}) {
  final tekst = (params as String? ?? '')
      .replaceAll('&', '&amp;')
      .replaceAll('<', '&lt;');
  return web.HTMLIFrameElement()
    ..srcdoc = '<p style="font-family: sans-serif">$tekst</p>'.toJS
    ..style.border = 'none'
    ..style.width = '100%'
    ..style.height = '100%';
}

void main() {
  ui_web.platformViewRegistry.registerViewFactory(typRamki, ramka);
  runApp(
    const ProviderScope(
      child: AplikacjaPrzykladu(
        ekran: Scaffold(
          body: HtmlElementView(
            viewType: typRamki,
            creationParams: 'Notatka z <iframe>: dynia musi być dojrzała.',
          ),
        ),
      ),
    ),
  );
}
