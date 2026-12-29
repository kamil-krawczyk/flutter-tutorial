/// Desktop: bazę otwiera jedna aplikacja, więc wystarcza jej kolejka.
Future<T> zBlokada<T>(String nazwa, Future<T> Function() operacja) =>
    operacja();
