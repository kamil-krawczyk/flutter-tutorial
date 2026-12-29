// Plik: packages/taskboard_shared/lib/src/webhook_signature.dart
import 'dart:convert';

import 'package:crypto/crypto.dart';

/// Nagłówek z podpisem webhooka: `t=<sekundy unixowe>,v1=<hmac hex>`.
const webhookSignatureHeader = 'x-taskboard-signature';

/// Nagłówek z numerem doręczenia: ten sam przy każdej próbie wysłania
/// tego samego powiadomienia, więc odbiorca może pomijać powtórzenia.
const webhookDeliveryHeader = 'x-taskboard-delivery';

/// Podpis treści [body] wysłanej w chwili [time]: HMAC-SHA256 z sekretem
/// urządzenia, liczony z `"<t>.<body>"`. Czas w podpisie chroni przed
/// ponownym wysłaniem przechwyconego żądania po latach.
String signWebhook(String secret, DateTime time, String body) {
  final t = time.millisecondsSinceEpoch ~/ 1000;
  final mac = Hmac(
    sha256,
    utf8.encode(secret),
  ).convert(utf8.encode('$t.$body'));
  return 't=$t,v1=$mac';
}

/// Czy [header] to poprawny podpis [body], nie starszy niż [tolerance].
bool verifyWebhook(
  String secret,
  String? header,
  String body, {
  DateTime? now,
  Duration tolerance = const Duration(minutes: 5),
}) {
  final parts = {
    for (final part in (header ?? '').split(','))
      if (part.split('=') case [final key, final value]) key: value,
  };
  final t = int.tryParse(parts['t'] ?? '');
  final given = parts['v1'];
  if (t == null || given == null) return false;
  final sent = DateTime.fromMillisecondsSinceEpoch(t * 1000, isUtc: true);
  if ((now ?? DateTime.now()).difference(sent).abs() > tolerance) return false;
  final expected = signWebhook(secret, sent, body).split('v1=').last;
  return _equalInConstantTime(expected, given);
}

/// Porównanie, którego czas nie zależy od miejsca pierwszej różnicy:
/// po czasie odpowiedzi nie da się zgadywać podpisu znak po znaku.
bool _equalInConstantTime(String a, String b) {
  if (a.length != b.length) return false;
  var difference = 0;
  for (var i = 0; i < a.length; i++) {
    difference |= a.codeUnitAt(i) ^ b.codeUnitAt(i);
  }
  return difference == 0;
}
