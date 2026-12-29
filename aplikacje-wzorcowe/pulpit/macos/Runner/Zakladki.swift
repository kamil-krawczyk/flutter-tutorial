import FlutterMacOS
import Foundation

/// Zakładki z zakresem bezpieczeństwa (moduł 3.1). Implementuje protokół
/// ZakladkiApi, który Pigeon wygenerował w ZakladkiApi.g.swift.
class Zakladki: ZakladkiApi {
  /// Pliki, do których przywrócono dostęp w tym uruchomieniu. Dostęp trwa
  /// do końca działania aplikacji, a każdy plik otwieramy najwyżej raz.
  private var otwarte: [String: URL] = [:]

  func utworz(sciezka: String) throws -> FlutterStandardTypedData? {
    do {
      let dane = try URL(fileURLWithPath: sciezka).bookmarkData(
        options: .withSecurityScope, includingResourceValuesForKeys: nil, relativeTo: nil)
      return FlutterStandardTypedData(bytes: dane)
    } catch {
      throw PigeonError(code: "zakladka", message: error.localizedDescription, details: nil)
    }
  }

  func otworz(zakladka: FlutterStandardTypedData) throws -> OtwartaZakladka {
    var nieaktualna = false
    let url: URL
    do {
      url = try URL(
        resolvingBookmarkData: zakladka.data, options: .withSecurityScope,
        relativeTo: nil, bookmarkDataIsStale: &nieaktualna)
    } catch {
      throw PigeonError(code: "zakladka", message: error.localizedDescription, details: nil)
    }
    if otwarte[url.path] == nil {
      guard url.startAccessingSecurityScopedResource() else {
        throw PigeonError(code: "dostep", message: url.path, details: nil)
      }
      otwarte[url.path] = url
    }
    return OtwartaZakladka(sciezka: url.path, nieaktualna: nieaktualna)
  }
}
