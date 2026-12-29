// Plik: packages/taskboard_shared/lib/src/models/project.dart
import 'json.dart';

/// Rola w projekcie. Kolejność ma znaczenie: każda rola ma uprawnienia
/// poprzednich.
enum ProjectRole {
  /// Czyta projekt i zadania.
  viewer,

  /// Dodatkowo tworzy, zmienia i usuwa zadania.
  editor,

  /// Dodatkowo zarządza członkami i usuwa projekt.
  owner;

  bool includes(ProjectRole other) => index >= other.index;

  static ProjectRole fromJson(Object? value) => switch (value) {
    'viewer' => viewer,
    'editor' => editor,
    'owner' => owner,
    _ => throw FormatException('Nieznana rola', value),
  };
}

/// Projekt: nazwana grupa zadań. [role] to rola zalogowanego użytkownika.
final class Project {
  final int id;
  final String name;
  final DateTime createdAt;
  final ProjectRole role;

  const Project({
    required this.id,
    required this.name,
    required this.createdAt,
    required this.role,
  });

  factory Project.fromJson(Map<String, Object?> json) => switch (json) {
    {
      'id': int id,
      'name': String name,
      'createdAt': Object createdAt,
      'role': Object role,
    } =>
      Project(
        id: id,
        name: name,
        createdAt: dateFromJson(createdAt),
        role: ProjectRole.fromJson(role),
      ),
    _ => throw FormatException('Niepoprawny projekt', json),
  };

  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    'createdAt': dateToJson(createdAt),
    'role': role.name,
  };
}

/// Dane nowego projektu, wysyłane przez klienta.
final class NewProject {
  final String name;

  const NewProject({required this.name});

  factory NewProject.fromJson(Map<String, Object?> json) => switch (json) {
    {'name': String name} => NewProject(name: name),
    _ => throw FormatException('Oczekiwano {"name": "..."}', json),
  };

  Map<String, Object?> toJson() => {'name': name};
}

/// Członek projektu.
final class Member {
  final int userId;
  final String email;
  final ProjectRole role;

  const Member({required this.userId, required this.email, required this.role});

  factory Member.fromJson(Map<String, Object?> json) => switch (json) {
    {'userId': int userId, 'email': String email, 'role': Object role} =>
      Member(userId: userId, email: email, role: ProjectRole.fromJson(role)),
    _ => throw FormatException('Niepoprawny członek', json),
  };

  Map<String, Object?> toJson() => {
    'userId': userId,
    'email': email,
    'role': role.name,
  };
}

/// Dodanie członka (albo zmiana jego roli) po adresie e-mail.
final class MemberRequest {
  final String email;
  final ProjectRole role;

  const MemberRequest({required this.email, required this.role});

  factory MemberRequest.fromJson(Map<String, Object?> json) => switch (json) {
    {'email': String email, 'role': Object role} => MemberRequest(
      email: email,
      role: ProjectRole.fromJson(role),
    ),
    _ => throw FormatException('Oczekiwano {"email", "role"}', json),
  };

  Map<String, Object?> toJson() => {'email': email, 'role': role.name};
}
