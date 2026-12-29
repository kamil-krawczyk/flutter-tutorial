import 'dart:async';
import 'dart:js_interop';

import 'package:web/web.dart' as web;

/// Czy przeglądarka ma sieć: wartość od razu, potem każda zmiana
/// (zdarzenia online i offline okna).
Stream<bool> stanSieci() {
  late final StreamController<bool> kontroler;
  void online(web.Event _) => kontroler.add(true);
  void offline(web.Event _) => kontroler.add(false);
  // Po jednej funkcji JS na zdarzenie, żeby removeEventListener je znalazł.
  final naOnline = online.toJS;
  final naOffline = offline.toJS;
  kontroler = StreamController<bool>(
    onListen: () {
      kontroler.add(web.window.navigator.onLine);
      web.window.addEventListener('online', naOnline);
      web.window.addEventListener('offline', naOffline);
    },
    onCancel: () {
      web.window.removeEventListener('online', naOnline);
      web.window.removeEventListener('offline', naOffline);
    },
  );
  return kontroler.stream;
}
