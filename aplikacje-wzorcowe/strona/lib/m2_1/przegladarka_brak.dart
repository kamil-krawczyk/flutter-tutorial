import 'przegladarka.dart';

/// Poza przeglądarką (maszyna wirtualna, desktop) tego API nie ma.
/// Testy podmieniają przegladarkaProvider na atrapę.
Przegladarka utworzPrzegladarke() =>
    throw UnsupportedError('API przeglądarki jest dostępne tylko na webie');
