// Plik: packages/taskboard_server/test/notifications_test.dart
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:shelf/shelf.dart';
import 'package:sqlite3/sqlite3.dart';
import 'package:taskboard_server/src/notify/devices.dart';
import 'package:taskboard_server/taskboard_server.dart';
import 'package:taskboard_shared/taskboard_shared.dart';
import 'package:test/test.dart';

import 'client_test.dart' show clientFor;
import 'helpers.dart';

/// Atrapa kanału: zapamiętuje doręczenia, a na żądanie zawodzi.
class FakeNotifier implements Notifier {
  final sent = <Delivery>[];
  var failing = false;

  @override
  Future<void> send(Delivery delivery) async {
    if (failing) throw const HttpException('Kanał niedostępny');
    sent.add(delivery);
  }
}

void main() {
  test('adresy webhooków: ochrona przed SSRF', () {
    String? check(String url, {bool local = false}) =>
        webhookUrlProblem(url, allowLocalhost: local);
    expect(check('https://example.com/hook'), isNull);
    expect(check('http://example.com/hook'), 'Wymagany jest HTTPS');
    expect(check('ftp://example.com/hook'), isNotNull);
    for (final internal in [
      'https://localhost/hook',
      'https://127.0.0.1/hook',
      'https://10.0.0.5/admin',
      'https://192.168.1.1/',
      'https://169.254.169.254/latest/meta-data', // metadane chmury
      'https://[::1]/hook',
      'https://[::]/hook',
      'https://[::ffff:169.254.169.254]/', // IPv4 zapisane w IPv6
      'https://[fd00::1]/hook',
      'https://100.64.0.1/hook',
      'https://localhost./hook',
    ]) {
      expect(check(internal), isNotNull, reason: internal);
    }
    expect(check('https://93.184.215.14/hook'), isNull);
    expect(check('https://[2606:4700:4700::1111]/hook'), isNull);
    expect(check('http://localhost:9999/hook', local: true), isNull);
    expect(check('https://10.0.0.5/admin', local: true), isNotNull);
  });

  group('z serwerem', () {
    late Database db;
    late NotificationOutbox outbox;
    late TaskboardApi ala, olek;
    var now = DateTime.utc(2026, 12, 3, 12);

    Future<TaskboardApi> apiFor(Handler handler, String email) async {
      final token = await loginAs(db, testSessions(db), email: email);
      final api = TaskboardApi(
        Uri.parse('http://localhost'),
        client: clientFor(handler),
      );
      await api.tokens.write(
        TokenPair(accessToken: token, refreshToken: '-', expiresIn: 900),
      );
      return api;
    }

    setUp(() async {
      db = testDatabase();
      now = DateTime.utc(2026, 12, 3, 12);
      outbox = NotificationOutbox(db, now: () => now, maxAttempts: 3);
      final handler = testHandler(db: db, notifications: outbox);
      ala = await apiFor(handler, 'ala@example.com');
      olek = await apiFor(handler, 'olek@example.com');
      await ala.createProject(const NewProject(name: 'Dom'));
      await ala.setMember(
        1,
        const MemberRequest(
          email: 'olek@example.com',
          role: ProjectRole.editor,
        ),
      );
    });

    test('rejestracja: sekret raz, lista tylko własnych, cudze: 404', () async {
      final registration = await ala.registerDevice(
        const NewDevice(kind: DeviceKind.file),
      );
      expect(registration.secret, hasLength(43)); // 32 bajty w base64url
      expect(await olek.listDevices(), isEmpty);
      await expectLater(
        olek.removeDevice(registration.device.id),
        throwsA(isA<ApiException>().having((e) => e.status, 'status', 404)),
      );
      await expectLater(
        ala.registerDevice(
          const NewDevice(
            kind: DeviceKind.webhook,
            address: 'http://localhost:1/x',
          ),
        ),
        throwsA(isA<ApiException>().having((e) => e.status, 'status', 422)),
      );
    });

    test(
      'zmiana zadania: powiadomienie dla innych członków, nie autora',
      () async {
        await ala.registerDevice(const NewDevice(kind: DeviceKind.file));
        await olek.registerDevice(const NewDevice(kind: DeviceKind.file));
        await olek.createTask(1, const NewTask(title: 'Mleko'));

        final due = outbox.due();
        expect(due, hasLength(1));
        expect(due.single.userId, 1); // Ala, nie Olek
        expect(jsonDecode(due.single.payload), {
          'event': 'task.created',
          'projectId': 1,
          'taskId': 1,
          'title': 'Mleko',
          'actorId': 2,
        });
      },
    );

    test('wysyłka: sukces, ponawianie z przerwami, w końcu „martwe”', () async {
      await ala.registerDevice(const NewDevice(kind: DeviceKind.file));
      final channel = FakeNotifier()..failing = true;
      final dispatcher = NotificationDispatcher(outbox, {
        DeviceKind.file: channel,
      });
      await olek.createTask(1, const NewTask(title: 'Mleko'));
      await dispatcher.stop(); // czeka na wysyłkę uruchomioną przez enqueue

      int attempts() =>
          db
                  .select('SELECT attempts FROM notification_outbox')
                  .single
                  .columnAt(0)
              as int;
      expect(attempts(), 1);
      expect(outbox.due(), isEmpty); // następna próba za 2 s
      now = now.add(const Duration(seconds: 2));
      expect(await dispatcher.runOnce(), 0);
      expect(attempts(), 2);

      now = now.add(const Duration(seconds: 4));
      channel.failing = false;
      expect(await dispatcher.runOnce(), 1);
      expect(channel.sent.single.userId, 1);

      // Drugie powiadomienie zawodzi trzy razy: martwe, bez kolejnych prób.
      channel.failing = true;
      await olek.createTask(1, const NewTask(title: 'Chleb'));
      await dispatcher.stop();
      for (var i = 0; i < 3; i++) {
        now = now.add(const Duration(hours: 1));
        await dispatcher.runOnce();
      }
      final dead = db
          .select(
            'SELECT attempts, failed_at FROM notification_outbox WHERE id = 2',
          )
          .single;
      expect(dead['attempts'], 3);
      expect(dead['failed_at'], isNotNull);
      expect(outbox.due(), isEmpty);
    });

    test('urządzenie wyrejestrowane w trakcie nieudanej wysyłki', () async {
      final device = await ala.registerDevice(
        const NewDevice(kind: DeviceKind.file),
      );
      outbox.onEnqueued = null;
      await olek.createTask(1, const NewTask(title: 'Mleko'));
      final id = outbox.due().single.id;
      await ala.removeDevice(device.device.id);
      outbox.markFailed(id, 'Kanał niedostępny'); // nie rzuca wyjątku
      expect(outbox.due(), isEmpty);
    });

    test(
      'powiadomienia przeżywają restart: nowy dyspozytor je wyśle',
      () async {
        await ala.registerDevice(const NewDevice(kind: DeviceKind.file));
        outbox.onEnqueued = null; // „serwer padł”, zanim cokolwiek wysłał
        await olek.createTask(1, const NewTask(title: 'Mleko'));

        final channel = FakeNotifier();
        final restarted = NotificationDispatcher(
          NotificationOutbox(db, now: () => now),
          {DeviceKind.file: channel},
        );
        expect(await restarted.runOnce(), 1);
      },
    );
  });

  group('webhook', () {
    late HttpServer receiver;
    final received = <(String?, String?, String)>[];
    var status = 204;

    setUp(() async {
      received.clear();
      status = 204;
      receiver = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      receiver.listen((request) async {
        received.add((
          request.headers.value(webhookSignatureHeader),
          request.headers.value(webhookDeliveryHeader),
          await utf8.decodeStream(request),
        ));
        request.response
          ..statusCode = status
          ..headers.set('location', 'http://169.254.169.254/');
        await request.response.close();
      });
    });
    tearDown(() => receiver.close(force: true));

    Delivery delivery() => Delivery(
      id: 7,
      userId: 1,
      kind: DeviceKind.webhook,
      address: 'http://localhost:${receiver.port}/hook',
      secret: 'sekret',
      payload: '{"event":"task.created"}',
    );

    test('podpisany POST z numerem doręczenia', () async {
      await WebhookNotifier(http.Client()).send(delivery());
      final (signature, deliveryId, body) = received.single;
      expect(deliveryId, '7');
      expect(body, '{"event":"task.created"}');
      expect(verifyWebhook('sekret', signature, body), isTrue);
    });

    test('nazwa wskazująca na adres lokalny: bez połączenia', () async {
      final target = 'http://hooks.example:${receiver.port}/hook';
      Future<List<InternetAddress>> lookup(String host) async => [
        InternetAddress.loopbackIPv4,
      ];
      final blocked = webhookClient(lookup: lookup);
      await expectLater(
        blocked.post(Uri.parse(target)),
        throwsA(isA<http.ClientException>()),
      );
      expect(received, isEmpty);
      final local = webhookClient(allowLocalhost: true, lookup: lookup);
      expect((await local.post(Uri.parse(target))).statusCode, 204);
    });

    test('limit czasu obejmuje też treść odpowiedzi', () async {
      final endless = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(endless.close);
      final closed = Completer<void>();
      endless.listen((socket) {
        socket.write('HTTP/1.1 200 OK\r\ncontent-length: 1000\r\n\r\nx');
        socket.listen(
          (_) {},
          onDone: closed.complete,
          onError: (Object _) => closed.complete(),
          cancelOnError: true,
        );
      });
      final notifier = WebhookNotifier(
        http.Client(),
        timeout: const Duration(milliseconds: 200),
      );
      final slow = Delivery(
        id: 8,
        userId: 1,
        kind: DeviceKind.webhook,
        address: 'http://localhost:${endless.port}/hook',
        secret: 'sekret',
        payload: '{}',
      );
      await expectLater(notifier.send(slow), throwsA(anything));
      await closed.future.timeout(const Duration(seconds: 2));
    });

    test('odpowiedź inna niż 2xx (także przekierowanie) to błąd', () async {
      for (final code in [500, 302]) {
        status = code;
        await expectLater(
          WebhookNotifier(http.Client()).send(delivery()),
          throwsA(isA<HttpException>()),
          reason: '$code',
        );
      }
      expect(received, hasLength(2)); // żadnego żądania pod adres z location
    });
  });
}
