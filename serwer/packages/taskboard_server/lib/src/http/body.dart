// Plik: packages/taskboard_server/lib/src/http/body.dart
import 'dart:convert';

import 'package:shelf/shelf.dart';
import 'package:taskboard_shared/taskboard_shared.dart';

import 'errors.dart';

/// Czyta treść żądania jako obiekt JSON i zamienia ją w model.
///
/// * zły `content-type` → `415`,
/// * zepsuty JSON albo nie-obiekt → `400`,
/// * poprawny JSON o złym kształcie (`fromJson` rzuca) → `422`,
/// * dane niezgodne z regułami ([validate]) → `422` z listą pól.
Future<T> readBody<T>(
  Request request,
  T Function(Map<String, Object?>) fromJson, {
  List<FieldError> Function(T)? validate,
}) async {
  if (request.mimeType != 'application/json') {
    throw const UnsupportedMediaType('Oczekiwano application/json');
  }
  final Object? json;
  try {
    json = jsonDecode(await request.readAsString());
  } on FormatException catch (e) {
    throw BadRequest('Niepoprawny JSON: ${e.message}');
  }
  if (json is! Map<String, Object?>) {
    throw const BadRequest('Oczekiwano obiektu JSON');
  }
  final T value;
  try {
    value = fromJson(json);
  } on FormatException catch (e) {
    throw ValidationFailed(const [], e.message);
  }
  final errors = validate?.call(value) ?? const [];
  if (errors.isNotEmpty) throw ValidationFailed(errors);
  return value;
}
