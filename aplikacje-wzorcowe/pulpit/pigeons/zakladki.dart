import 'package:pigeon/pigeon.dart';

@ConfigurePigeon(
  PigeonOptions(
    dartOut: 'lib/m3_1/zakladki_api.g.dart',
    swiftOut: 'macos/Runner/ZakladkiApi.g.swift',
    gobjectHeaderOut: 'linux/runner/zakladki_api.g.h',
    gobjectSourceOut: 'linux/runner/zakladki_api.g.cc',
    dartPackageName: 'pulpit',
  ),
)
/// Plik otwarty z zakładki: gdzie jest teraz i czy zakładkę trzeba
/// utworzyć od nowa (plik przeniesiony albo zmieniony).
class OtwartaZakladka {
  OtwartaZakladka({required this.sciezka, required this.nieaktualna});

  String sciezka;
  bool nieaktualna;
}

/// Zakładki z zakresem bezpieczeństwa (piaskownica macOS).
@HostApi()
abstract class ZakladkiApi {
  /// Zakładka pliku, do którego aplikacja ma teraz dostęp, albo null,
  /// gdy system zakładek nie potrzebuje (Linux).
  Uint8List? utworz(String sciezka);

  /// Przywraca dostęp do pliku z zakładki.
  OtwartaZakladka otworz(Uint8List zakladka);
}
