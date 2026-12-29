// Plik: packages/taskboard_shared/lib/src/models/page.dart
/// Jedna strona listy. [nextCursor] równe `null` oznacza ostatnią stronę.
final class Page<T> {
  final List<T> items;
  final String? nextCursor;

  const Page({required this.items, this.nextCursor});

  factory Page.fromJson(
    Map<String, Object?> json,
    T Function(Map<String, Object?>) itemFromJson,
  ) => switch (json) {
    {'items': List<Object?> items, 'nextCursor': final String? next} => Page(
      items: [
        for (final item in items)
          if (item case final Map<String, Object?> map)
            itemFromJson(map)
          else
            throw FormatException('Niepoprawny element strony', item),
      ],
      nextCursor: next,
    ),
    _ => throw FormatException('Niepoprawna strona', json),
  };

  Map<String, Object?> toJson(Map<String, Object?> Function(T) itemToJson) => {
    'items': [for (final item in items) itemToJson(item)],
    'nextCursor': nextCursor,
  };
}
