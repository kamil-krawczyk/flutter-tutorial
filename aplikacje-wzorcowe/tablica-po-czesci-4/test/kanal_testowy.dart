import 'dart:async';
import 'dart:convert';

import 'package:stream_channel/stream_channel.dart';
import 'package:taskboard_shared/taskboard_shared.dart'
    show ClientMessage, ServerMessage;
import 'package:web_socket_channel/web_socket_channel.dart';

/// Gniazdo WebSocket w pamięci, jak FakeSocket w testach LiveWatcher
/// (pakiet wspólny). Wiadomości od aplikacji trafiają do [odbierz],
/// a „serwer” odpowiada przez [wyslij] i [zamknij].
class KanalTestowy
    with StreamChannelMixin<dynamic>
    implements WebSocketChannel {
  KanalTestowy(this.odbierz) : ready = Future.value();

  /// Kanał, który się nie połączy: serwer nieosiągalny.
  KanalTestowy.nieudany()
    : odbierz = _nic,
      ready = Future.error(WebSocketChannelException('Brak połączenia'));

  final void Function(KanalTestowy kanal, ClientMessage wiadomosc) odbierz;
  final _przychodzace = StreamController<dynamic>();

  @override
  final Future<void> ready;
  @override
  int? closeCode;
  @override
  String? closeReason;

  void wyslij(ServerMessage wiadomosc) {
    if (!_przychodzace.isClosed) {
      _przychodzace.add(jsonEncode(wiadomosc.toJson()));
    }
  }

  void zamknij([int? kod]) {
    if (_przychodzace.isClosed) return;
    closeCode = kod;
    unawaited(_przychodzace.close());
  }

  bool get zamkniety => _przychodzace.isClosed;

  @override
  Stream<dynamic> get stream => _przychodzace.stream;
  @override
  late final WebSocketSink sink = _Wyjscie(this);
  @override
  String? get protocol => null;

  static void _nic(KanalTestowy _, ClientMessage _) {}
}

class _Wyjscie implements WebSocketSink {
  _Wyjscie(this._kanal);

  final KanalTestowy _kanal;

  @override
  void add(Object? data) => _kanal.odbierz(
    _kanal,
    ClientMessage.fromJson(jsonDecode(data as String) as Map<String, Object?>),
  );
  @override
  Future<void> close([int? closeCode, String? closeReason]) async =>
      _kanal.zamknij(closeCode);
  @override
  void addError(Object error, [StackTrace? stackTrace]) {}
  @override
  Future<void> addStream(Stream<dynamic> stream) => stream.forEach(add);
  @override
  Future<void> get done => Future.value();
}
