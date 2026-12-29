// Plik: packages/taskboard_shared/lib/src/api.dart
/// Wersja API, którą rozumieją serwer i klienci.
const apiVersion = 1;

/// Domyślny port serwera tablicy zadań.
const defaultPort = 8080;

/// Ścieżka endpointu sprawdzającego, czy serwer działa.
const healthPath = '/health';

/// Prefiks wszystkich endpointów API.
const apiPrefix = '/api';

/// Informacje o API i czas serwera.
const infoPath = '$apiPrefix/info';

/// Nagłówek z kluczem idempotencji żądania `POST` (moduł 6.3).
const idempotencyKeyHeader = 'idempotency-key';
