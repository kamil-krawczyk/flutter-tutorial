import 'package:freezed_annotation/freezed_annotation.dart';

part 'zadanie.freezed.dart';
part 'zadanie.g.dart';

/// Jedno zadanie. Niezmienne: zmiana oznacza nowy obiekt z copyWith.
@freezed
abstract class Zadanie with _$Zadanie {
  const factory Zadanie({
    required int id,
    @JsonKey(name: 'title') required String tytul,
    @JsonKey(name: 'done') @Default(false) bool zrobione,
  }) = _Zadanie;

  factory Zadanie.fromJson(Map<String, Object?> json) =>
      _$ZadanieFromJson(json);
}
