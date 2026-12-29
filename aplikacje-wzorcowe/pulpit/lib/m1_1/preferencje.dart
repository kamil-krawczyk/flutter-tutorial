import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:shared_preferences/shared_preferences.dart';

part 'preferencje.g.dart';

/// Preferencje z pamięcią podręczną: odczyt jest synchroniczny.
/// Tworzy je main() przed runApp i podstawia przez overrideWithValue.
@Riverpod(keepAlive: true)
SharedPreferencesWithCache preferencje(Ref ref) =>
    throw UnimplementedError('Podstaw preferencje w ProviderScope(overrides:)');
