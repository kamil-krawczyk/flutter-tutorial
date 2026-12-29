import Cocoa
import FlutterMacOS

@main
class AppDelegate: FlutterAppDelegate {
  // Okno schowane do zasobnika to nie koniec aplikacji (desktop 2.3).
  override func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
    return false
  }

  override func applicationSupportsSecureRestorableState(_ app: NSApplication) -> Bool {
    return true
  }

  // Kliknięcie ikony w Docku albo ponowne uruchomienie (open) przy oknie
  // schowanym do zasobnika: pokaż okno.
  override func applicationShouldHandleReopen(
    _ sender: NSApplication, hasVisibleWindows flag: Bool
  ) -> Bool {
    if !flag {
      mainFlutterWindow?.makeKeyAndOrderFront(nil)
    }
    return true
  }
}
