import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:shared_preferences/shared_preferences.dart';

part 'preferencje.g.dart';

/// Trwały zapis małych wartości (shared_preferences): na macOS plik plist
/// w kontenerze aplikacji, na Linuksie plik JSON w katalogu danych
/// użytkownika, w przeglądarce localStorage. Bez szyfrowania.
@Riverpod(keepAlive: true)
SharedPreferencesAsync preferencje(Ref ref) => SharedPreferencesAsync();
