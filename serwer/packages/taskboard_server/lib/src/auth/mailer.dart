// Plik: packages/taskboard_server/lib/src/auth/mailer.dart
import 'dart:io';

/// Wiadomość e-mail.
final class Email {
  final String to;
  final String subject;
  final String body;

  const Email({required this.to, required this.subject, required this.body});
}

/// Wysyłka e-maili. Serwer zna tylko ten interfejs; sposób wysyłki
/// (plik, SMTP, API dostawcy) to sprawa implementacji.
abstract interface class Mailer {
  Future<void> send(Email email);
}

/// Zapisuje wiadomości do plików w katalogu [dir] zamiast je wysyłać.
/// Do pracy lokalnej: „skrzynka” to katalog, który można przejrzeć.
class FileMailer implements Mailer {
  final String dir;
  var _counter = 0;

  FileMailer(this.dir);

  @override
  Future<void> send(Email email) async {
    await Directory(dir).create(recursive: true);
    final stamp = DateTime.now().toUtc().toIso8601String().replaceAll(':', '-');
    final file = File('$dir/$stamp-${_counter++}.txt');
    await file.writeAsString(
      'To: ${email.to}\nSubject: ${email.subject}\n\n${email.body}\n',
    );
  }
}
