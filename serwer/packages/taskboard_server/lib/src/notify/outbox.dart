// Plik: packages/taskboard_server/lib/src/notify/outbox.dart
import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:sqlite3/sqlite3.dart';
import 'package:taskboard_shared/taskboard_shared.dart';

import '../data/transactions.dart';
import 'notifier.dart';

/// Kolejka powiadomień w bazie (wzorzec *outbox*): obsługa żądania
/// tylko zapisuje, co trzeba wysłać, a wysyłką zajmuje się
/// [NotificationDispatcher] w tle. Żądanie nie czeka na wolny webhook,
/// a powiadomienia przeżywają restart serwera i są ponawiane.
class NotificationOutbox {
  final Database _db;
  final DateTime Function() _now;

  /// Po tylu nieudanych próbach powiadomienie trafia do „martwych”.
  final int maxAttempts;

  /// Wywoływane po dodaniu powiadomień (dyspozytor może wysłać od razu).
  void Function()? onEnqueued;

  NotificationOutbox(this._db, {DateTime Function()? now, this.maxAttempts = 8})
    : _now = now ?? (() => DateTime.now().toUtc());

  /// Dodaje powiadomienie dla wszystkich urządzeń użytkowników [userIds].
  void enqueue(Iterable<int> userIds, Map<String, Object?> payload) {
    if (userIds.isEmpty) return;
    final now = dateToJson(_now());
    final body = jsonEncode(payload);
    _db.transaction(() {
      for (final userId in userIds) {
        _db.execute(
          'INSERT INTO notification_outbox '
          '(device_id, payload, created_at, next_attempt_at) '
          'SELECT id, ?, ?, ? FROM devices WHERE user_id = ?',
          [body, now, now, userId],
        );
      }
    });
    onEnqueued?.call();
  }

  /// Powiadomienia, na które przyszła pora, od najstarszych.
  List<Delivery> due({int limit = 50}) => [
    for (final row in _db.select(
      'SELECT o.id, o.payload, d.user_id, d.kind, d.address, d.secret '
      'FROM notification_outbox o JOIN devices d ON d.id = o.device_id '
      'WHERE o.sent_at IS NULL AND o.failed_at IS NULL '
      'AND o.next_attempt_at <= ? ORDER BY o.id LIMIT ?',
      [dateToJson(_now()), limit],
    ))
      Delivery(
        id: row['id'] as int,
        userId: row['user_id'] as int,
        kind: DeviceKind.values.byName(row['kind'] as String),
        address: row['address'] as String,
        secret: row['secret'] as String,
        payload: row['payload'] as String,
      ),
  ];

  void markSent(int id) => _db.execute(
    'UPDATE notification_outbox SET sent_at = ? WHERE id = ?',
    [dateToJson(_now()), id],
  );

  /// Nieudana próba: następna za 2^n sekund (najwyżej godzinę), a po
  /// [maxAttempts] próbach powiadomienie jest oznaczane jako martwe.
  void markFailed(int id, String error) {
    final row = _db.select(
      'SELECT attempts FROM notification_outbox WHERE id = ?',
      [id],
    ).firstOrNull;
    if (row == null) return; // urządzenie wyrejestrowano w trakcie wysyłki
    final attempts = (row['attempts'] as int) + 1;
    final now = _now();
    final delay = Duration(seconds: min(pow(2, attempts).toInt(), 3600));
    _db.execute(
      'UPDATE notification_outbox SET attempts = ?, last_error = ?, '
      'next_attempt_at = ?, failed_at = ? WHERE id = ?',
      [
        attempts,
        error,
        dateToJson(now.add(delay)),
        attempts >= maxAttempts ? dateToJson(now) : null,
        id,
      ],
    );
  }
}

/// Wysyła powiadomienia z kolejki: co [interval] i zaraz po dodaniu nowych.
class NotificationDispatcher {
  final NotificationOutbox outbox;
  final Map<DeviceKind, Notifier> notifiers;
  final Duration interval;

  /// Błąd samej kolejki (np. bazy), a nie jednego odbiorcy. Wysyłka działa
  /// poza żądaniem: nieobsłużony wyjątek zakończyłby cały serwer.
  final void Function(Object error, StackTrace stack) onError;
  Timer? _timer;
  Future<void>? _running;
  var _again = false;
  var _stopping = false;

  NotificationDispatcher(
    this.outbox,
    this.notifiers, {
    this.interval = const Duration(seconds: 1),
    this.onError = _printError,
  }) {
    outbox.onEnqueued = wake;
  }

  static void _printError(Object error, StackTrace stack) =>
      print('Błąd wysyłki powiadomień: $error\n$stack');

  void start() => _timer ??= Timer.periodic(interval, (_) => wake());

  /// Uruchamia wysyłkę; gdy już trwa, każe jej zrobić jeszcze jedno
  /// przejście (nowe powiadomienia nie czekają do następnego taktu).
  void wake() {
    if (_running != null) {
      _again = true;
      return;
    }
    _running = _drain().catchError(onError).whenComplete(() => _running = null);
  }

  Future<void> _drain() async {
    do {
      _again = false;
      await runOnce();
    } while (_again && !_stopping);
  }

  /// Jedno przejście przez kolejkę; zwraca liczbę wysłanych.
  Future<int> runOnce() async {
    var sent = 0;
    for (final delivery in outbox.due()) {
      if (_stopping) break; // reszta poczeka w kolejce w bazie
      try {
        await notifiers[delivery.kind]!.send(delivery);
        outbox.markSent(delivery.id);
        sent++;
      } catch (e) {
        outbox.markFailed(delivery.id, '$e');
      }
    }
    return sent;
  }

  /// Zatrzymuje wysyłkę: czeka tylko na powiadomienie, które jest właśnie
  /// wysyłane (moduł 8.1).
  Future<void> stop() async {
    _timer?.cancel();
    _timer = null;
    _stopping = true;
    await _running;
    _stopping = false;
  }
}
