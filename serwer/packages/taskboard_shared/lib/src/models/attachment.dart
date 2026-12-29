// Plik: packages/taskboard_shared/lib/src/models/attachment.dart
/// Plik dołączony do zadania.
final class Attachment {
  /// Nazwa pliku na serwerze, bezpieczna do użycia w adresie.
  final String name;
  final int size;
  final String contentType;
  final bool hasThumbnail;

  const Attachment({
    required this.name,
    required this.size,
    required this.contentType,
    required this.hasThumbnail,
  });

  factory Attachment.fromJson(Map<String, Object?> json) => switch (json) {
    {
      'name': String name,
      'size': int size,
      'contentType': String contentType,
      'hasThumbnail': bool hasThumbnail,
    } =>
      Attachment(
        name: name,
        size: size,
        contentType: contentType,
        hasThumbnail: hasThumbnail,
      ),
    _ => throw FormatException('Niepoprawny załącznik', json),
  };

  Map<String, Object?> toJson() => {
    'name': name,
    'size': size,
    'contentType': contentType,
    'hasThumbnail': hasThumbnail,
  };
}
