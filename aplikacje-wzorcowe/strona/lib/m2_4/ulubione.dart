import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:shared_preferences/shared_preferences.dart';

part 'ulubione.g.dart';

/// Klucz listy ulubionych. W przeglądarce SharedPreferencesAsync używa go
/// wprost jako klucza localStorage, bez przedrostka.
const kluczUlubionych = 'ulubione';

@Riverpod(keepAlive: true)
SharedPreferencesAsync preferencje(Ref ref) => SharedPreferencesAsync();

/// Identyfikatory ulubionych przepisów.
@riverpod
class Ulubione extends _$Ulubione {
  @override
  Future<Set<String>> build() async {
    final preferencje = ref.watch(preferencjeProvider);
    return {...?await preferencje.getStringList(kluczUlubionych)};
  }

  Future<void> przelacz(String id) async {
    final ulubione = {...await future};
    if (!ulubione.remove(id)) ulubione.add(id);
    await ref
        .read(preferencjeProvider)
        .setStringList(kluczUlubionych, ulubione.toList()..sort());
    state = AsyncData(ulubione);
  }
}
