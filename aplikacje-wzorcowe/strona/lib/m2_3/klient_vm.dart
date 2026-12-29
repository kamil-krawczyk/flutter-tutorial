import 'package:http/http.dart' as http;

/// Poza przeglądarką ciasteczkami nikt nie zarządza: IOClient ich
/// nie zapisuje ani nie wysyła sam.
http.Client klientZCiasteczkami() => http.Client();

/// Poza przeglądarką nie ma document.cookie.
String ciasteczkaStrony() => '';
