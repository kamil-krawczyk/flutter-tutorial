// Plik: packages/taskboard_shared/lib/src/app_version.dart

/// Nagłówek, w którym klient podaje wersję aplikacji (np. `1.4.2`).
const appVersionHeader = 'x-app-version';

/// Typ błędu (Problem Details), gdy wersja aplikacji jest za stara.
const upgradeRequiredType = 'upgrade-required';

/// Wersja aplikacji w postaci `major.minor.patch`. Dopisek po `+`
/// (numer kompilacji, np. `1.4.2+57` z pubspec aplikacji Flutter) jest
/// pomijany: nie wpływa na zgodność z API.
final class AppVersion implements Comparable<AppVersion> {
  final int major, minor, patch;

  const AppVersion(this.major, this.minor, this.patch);

  static final _pattern = RegExp(r'^(\d{1,6})\.(\d{1,6})\.(\d{1,6})(\+.*)?$');

  factory AppVersion.parse(String text) {
    final match = _pattern.firstMatch(text.trim());
    if (match == null) {
      throw FormatException('Wersja musi mieć postać 1.2.3', text);
    }
    return AppVersion(
      int.parse(match[1]!),
      int.parse(match[2]!),
      int.parse(match[3]!),
    );
  }

  static AppVersion? tryParse(String text) {
    try {
      return AppVersion.parse(text);
    } on FormatException {
      return null;
    }
  }

  /// Porównanie liczbowe, pole po polu: `1.10.0` > `1.9.0`
  /// (porównanie napisów dałoby odwrotny wynik).
  @override
  int compareTo(AppVersion other) => switch (major.compareTo(other.major)) {
    0 => switch (minor.compareTo(other.minor)) {
      0 => patch.compareTo(other.patch),
      final c => c,
    },
    final c => c,
  };

  bool operator <(AppVersion other) => compareTo(other) < 0;

  @override
  bool operator ==(Object other) =>
      other is AppVersion && compareTo(other) == 0;

  @override
  int get hashCode => Object.hash(major, minor, patch);

  @override
  String toString() => '$major.$minor.$patch';
}
