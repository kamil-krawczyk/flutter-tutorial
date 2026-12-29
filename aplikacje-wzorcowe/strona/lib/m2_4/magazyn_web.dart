import 'dart:js_interop';

import 'package:web/web.dart' as web;

import 'magazyn.dart';

MagazynPrzegladarki utworzMagazyn() => _MagazynWeb();

class _MagazynWeb implements MagazynPrzegladarki {
  web.StorageManager get _storage => web.window.navigator.storage;

  @override
  Future<({int zajete, int limit})> szacunek() async {
    final szacunek = await _storage.estimate().toDart;
    return (zajete: szacunek.usage, limit: szacunek.quota);
  }

  @override
  Future<bool> trwaly() async => (await _storage.persisted().toDart).toDart;

  @override
  Future<bool> poprosOTrwalosc() async =>
      (await _storage.persist().toDart).toDart;

  @override
  List<String> kluczeLocalStorage() {
    final magazyn = web.window.localStorage;
    return [for (var i = 0; i < magazyn.length; i++) magazyn.key(i)!]..sort();
  }
}
