import Cocoa
import FlutterMacOS

class MainFlutterWindow: NSWindow {
  override func awakeFromNib() {
    let flutterViewController = FlutterViewController()
    let windowFrame = self.frame
    self.contentViewController = flutterViewController
    self.setFrame(windowFrame, display: true)
    // Położenie i rozmiar okna przywraca aplikacja (lib/pulpit/okno.dart).
    // Przywracanie stanu AppKit robiłoby to samo później i nadpisało jej
    // geometrię zapisaną przy poprzednim zamknięciu okna.
    self.isRestorable = false

    RegisterGeneratedPlugins(registry: flutterViewController)

    super.awakeFromNib()
  }
}
