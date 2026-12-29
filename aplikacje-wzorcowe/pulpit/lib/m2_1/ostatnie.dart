import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../m1_1/preferencje.dart';

part 'ostatnie.g.dart';

/// Lista „Otwórz ostatnie”: ścieżki plików, najnowszy pierwszy, bez
/// powtórzeń. W piaskownicy macOS sama ścieżka nie przywraca dostępu
/// po ponownym uruchomieniu (moduł 2.1, sekcja 2).
@Riverpod(keepAlive: true)
class OstatnioOtwierane extends _$OstatnioOtwierane {
  static const klucz = 'pliki.ostatnie';
  static const najwyzej = 5;

  @override
  List<String> build() =>
      ref.watch(preferencjeProvider).getStringList(klucz) ?? const [];

  Future<void> dodaj(String sciezka) => _ustaw(
    [sciezka, ...state.where((s) => s != sciezka)].take(najwyzej).toList(),
  );

  Future<void> usun(String sciezka) =>
      _ustaw([...state.where((s) => s != sciezka)]);

  Future<void> _ustaw(List<String> sciezki) async {
    state = sciezki;
    await ref.read(preferencjeProvider).setStringList(klucz, sciezki);
  }
}
