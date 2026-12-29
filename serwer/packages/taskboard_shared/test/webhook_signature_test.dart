// Plik: packages/taskboard_shared/test/webhook_signature_test.dart
import 'package:taskboard_shared/taskboard_shared.dart';
import 'package:test/test.dart';

void main() {
  final sent = DateTime.utc(2026, 12, 3, 12);
  const body = '{"event":"task.updated"}';
  final header = signWebhook('sekret', sent, body);

  test('poprawny podpis przechodzi', () {
    expect(header, startsWith('t=${sent.millisecondsSinceEpoch ~/ 1000},v1='));
    expect(verifyWebhook('sekret', header, body, now: sent), isTrue);
  });

  test('zmieniona treść, zły sekret, brak nagłówka: odrzucone', () {
    expect(
      verifyWebhook('sekret', header, '{"event":"x"}', now: sent),
      isFalse,
    );
    expect(verifyWebhook('inny', header, body, now: sent), isFalse);
    expect(verifyWebhook('sekret', null, body, now: sent), isFalse);
  });

  test('stary podpis (powtórzone przechwycone żądanie): odrzucony', () {
    final later = sent.add(const Duration(minutes: 6));
    expect(verifyWebhook('sekret', header, body, now: later), isFalse);
  });
}
