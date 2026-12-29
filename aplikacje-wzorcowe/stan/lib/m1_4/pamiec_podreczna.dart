import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

extension ZachowajPrzez on Ref {
  /// Provider autoDispose nie znika od razu, gdy przestaje być obserwowany,
  /// tylko po [czas]. Jeśli ktoś wróci wcześniej, odliczanie się zeruje.
  void zachowajPrzez(Duration czas) {
    final link = keepAlive();
    Timer? minutnik;
    onCancel(() => minutnik = Timer(czas, link.close));
    onResume(() => minutnik?.cancel());
    onDispose(() => minutnik?.cancel());
  }
}
