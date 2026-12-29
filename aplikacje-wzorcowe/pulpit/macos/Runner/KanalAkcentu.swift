import Cocoa
import FlutterMacOS

/// Kolor akcentu systemu dla Darta (moduł 3.1): metoda „pobierz” w kanale
/// pulpit/akcent i zmiany w strumieniu pulpit/akcent/zmiany. Rejestruje się
/// tak jak wtyczki z pub.dev w GeneratedPluginRegistrant.swift.
class KanalAkcentu: NSObject, FlutterPlugin, FlutterStreamHandler {
  private var obserwator: NSObjectProtocol?

  static func register(with registrar: FlutterPluginRegistrar) {
    let kanal = FlutterMethodChannel(
      name: "pulpit/akcent", binaryMessenger: registrar.messenger)
    kanal.setMethodCallHandler { wywolanie, wynik in
      switch wywolanie.method {
      case "pobierz":
        wynik(akcent())
      default:
        wynik(FlutterMethodNotImplemented)  // w Darcie MissingPluginException
      }
    }
    let zmiany = FlutterEventChannel(
      name: "pulpit/akcent/zmiany", binaryMessenger: registrar.messenger)
    zmiany.setStreamHandler(KanalAkcentu())
  }

  /// Akcent w sRGB jako liczba 0xAARRGGBB, jak Color.toARGB32() w Darcie.
  static func akcent() -> Int? {
    guard let kolor = NSColor.controlAccentColor.usingColorSpace(.sRGB) else {
      return nil
    }
    let skladowe = [
      kolor.alphaComponent, kolor.redComponent, kolor.greenComponent, kolor.blueComponent,
    ]
    return skladowe.reduce(0) { $0 << 8 | Int(($1 * 255).rounded()) }
  }

  // Dart zaczął słuchać strumienia: od teraz każda zmiana kolorów systemu
  // wysyła nowy akcent. Obserwator działa w wątku głównym (queue: .main),
  // tak jak cały kod tego kanału.
  func onListen(
    withArguments arguments: Any?, eventSink zdarzenie: @escaping FlutterEventSink
  ) -> FlutterError? {
    obserwator = NotificationCenter.default.addObserver(
      forName: NSColor.systemColorsDidChangeNotification, object: nil, queue: .main
    ) { _ in
      zdarzenie(KanalAkcentu.akcent())
    }
    return nil
  }

  // Dart przestał słuchać (anulował subskrypcję).
  func onCancel(withArguments arguments: Any?) -> FlutterError? {
    if let obserwator {
      NotificationCenter.default.removeObserver(obserwator)
    }
    obserwator = nil
    return nil
  }
}
