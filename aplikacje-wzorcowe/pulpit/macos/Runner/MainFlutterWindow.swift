import Cocoa
import FlutterMacOS

class MainFlutterWindow: NSWindow, NSWindowDelegate {
  override func awakeFromNib() {
    let flutterViewController = FlutterViewController()
    self.contentViewController = flutterViewController

    // Rozmiar startowy i najmniejszy obszaru Fluttera, w punktach.
    // Obowiązują od pierwszej chwili, zanim Dart cokolwiek narysuje.
    self.setContentSize(NSSize(width: 1000, height: 700))
    self.contentMinSize = NSSize(width: 480, height: 360)
    self.center()
    self.delegate = self

    RegisterGeneratedPlugins(registry: flutterViewController)

    // Kanały aplikacji (moduł 3.1): pisany ręcznie i wygenerowany przez Pigeon.
    KanalAkcentu.register(with: flutterViewController.registrar(forPlugin: "KanalAkcentu"))
    ZakladkiApiSetup.setUp(
      binaryMessenger: flutterViewController.engine.binaryMessenger, api: Zakladki())

    super.awakeFromNib()
  }

  // Przycisk zamknięcia okna zamyka całą aplikację, więc najpierw pyta
  // aplikację (AppLifecycleListener.onExitRequested). Okno zostaje otwarte,
  // dopóki Dart nie odpowie; zamknie się razem z aplikacją.
  func windowShouldClose(_ sender: NSWindow) -> Bool {
    NSApp.terminate(sender)
    return false
  }
}
