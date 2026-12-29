import 'package:http/browser_client.dart';
import 'package:http/http.dart' as http;
import 'package:web/web.dart' as web;

/// Klient, który dołącza ciasteczka także do zapytań pod inny origin
/// i zapisuje ciasteczka z ich odpowiedzi (fetch z credentials: include).
http.Client klientZCiasteczkami() =>
    BrowserClient(requestCredentials: .include);

/// Ciasteczka, które widzi skrypt strony (bez tych z HttpOnly).
String ciasteczkaStrony() => web.document.cookie;
