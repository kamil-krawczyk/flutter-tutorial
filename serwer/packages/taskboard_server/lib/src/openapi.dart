// Plik: packages/taskboard_server/lib/src/openapi.dart
import 'package:taskboard_shared/taskboard_shared.dart';

/// Specyfikacja API w formacie OpenAPI 3.1, serwowana pod
/// `/api/openapi.json`. Testy pilnują, żeby zgadzała się z routerem
/// i z modelami.
Map<String, Object?> openApiSpec() => {
  'openapi': '3.1.0',
  'info': {'title': 'Tablica zadań', 'version': '$apiVersion'},
  // Domyślnie każda operacja wymaga tokenu; publiczne mają `security: []`.
  'security': [
    {'bearer': <String>[]},
  ],
  'paths': {
    healthPath: {
      'get': _op(
        'Proces żyje (liveness)',
        ok: _object({'status': _string, 'apiVersion': _int}),
        public: true,
      ),
    },
    '/ready': {
      'get': _op(
        'Gotowość do przyjmowania ruchu (readiness); 503 przy zamykaniu',
        ok: _object({'status': _string, 'pendingNotifications': _int}),
        public: true,
      ),
    },
    infoPath: {
      'get': _op(
        'Wersja API, czas serwera i minimalna wersja aplikacji',
        ok: _object(
          {
            'apiVersion': _int,
            'serverTime': _dateTime,
            'minAppVersion': _string,
          },
          required: ['apiVersion', 'serverTime'],
        ),
        public: true,
      ),
    },
    '$apiPrefix/openapi.json': {
      'get': _op('Ta specyfikacja', ok: {'type': 'object'}, public: true),
    },
    '$apiPrefix/live': {
      'get': _op(
        'Kanał na żywo: WebSocket (101 Switching Protocols); protokół '
        'wiadomości w taskboard_shared/lib/src/live/messages.dart',
        raw: {
          '101': {'description': 'Połączenie WebSocket'},
        },
        errors: [400, 403],
        public: true,
      ),
    },
    '$apiPrefix/auth/register': {
      'post': _op(
        'Rejestracja (odpowiedź taka sama dla zajętego adresu)',
        body: 'Credentials',
        accepted: true,
        errors: [422],
        public: true,
      ),
    },
    '$apiPrefix/auth/login': {
      'post': _op(
        'Logowanie: para tokenów',
        body: 'LoginRequest',
        ok: _ref('TokenPair'),
        errors: [401, 422, 429],
        public: true,
      ),
    },
    '$apiPrefix/auth/refresh': {
      'post': _op(
        'Nowa para tokenów za token odświeżania',
        body: 'RefreshRequest',
        ok: _ref('TokenPair'),
        errors: [401],
        public: true,
      ),
    },
    '$apiPrefix/auth/verify-email': {
      'post': _op(
        'Potwierdzenie adresu e-mail tokenem z wiadomości',
        body: 'TokenConfirmation',
        errors: [400, 422],
        public: true,
      ),
    },
    '$apiPrefix/auth/password-reset': {
      'post': _op(
        'Link do resetu hasła (odpowiedź taka sama dla nieznanego adresu)',
        body: 'PasswordResetRequest',
        accepted: true,
        errors: [422],
        public: true,
      ),
    },
    '$apiPrefix/auth/password-reset/confirm': {
      'post': _op(
        'Nowe hasło z tokenem z wiadomości',
        body: 'TokenConfirmation',
        errors: [400, 422],
        public: true,
      ),
    },
    '$apiPrefix/auth/logout': {
      'post': _op('Wylogowanie tego urządzenia', errors: [401]),
    },
    '$apiPrefix/auth/logout-all': {
      'post': _op('Wylogowanie wszystkich urządzeń', errors: [401]),
    },
    '$apiPrefix/audit': {
      'get': _op(
        'Ostatnia aktywność na koncie (log audytowy)',
        ok: _arrayOf('AuditEntry'),
        errors: [401],
      ),
    },
    '$apiPrefix/devices': {
      'get': _op('Urządzenia do powiadomień', ok: _arrayOf('Device')),
      'post': _op(
        'Rejestracja urządzenia; sekret tylko w tej odpowiedzi',
        body: 'NewDevice',
        created: 'DeviceRegistration',
        errors: [422],
      ),
    },
    '$apiPrefix/devices/{id}': {
      'parameters': [_idParam],
      'delete': _op('Wyrejestrowanie urządzenia', errors: [404]),
    },
    '$apiPrefix/auth/sessions': {
      'get': _op(
        'Zalogowane urządzenia',
        ok: _arrayOf('SessionInfo'),
        errors: [401],
      ),
    },
    '$apiPrefix/auth/sessions/{id}': {
      'parameters': [_idParam],
      'delete': _op('Wylogowanie wskazanego urządzenia', errors: [401, 404]),
    },
    '$apiPrefix/projects': {
      'get': _op('Lista projektów', ok: _arrayOf('Project')),
      'post': _op(
        'Nowy projekt',
        body: 'NewProject',
        created: 'Project',
        errors: [422],
      ),
    },
    '$apiPrefix/projects/{id}': {
      'parameters': [_idParam],
      'get': _op('Jeden projekt', ok: _ref('Project'), errors: [404]),
      'delete': _op(
        'Usunięcie projektu z zadaniami (właściciel)',
        errors: [403, 404],
      ),
    },
    '$apiPrefix/projects/{id}/members': {
      'parameters': [_idParam],
      'get': _op('Członkowie projektu', ok: _arrayOf('Member'), errors: [404]),
      'post': _op(
        'Dodanie członka albo zmiana roli (właściciel)',
        body: 'MemberRequest',
        ok: _ref('Member'),
        errors: [403, 404, 409, 422],
      ),
    },
    '$apiPrefix/projects/{id}/members/{userId}': {
      'parameters': [
        _idParam,
        {'name': 'userId', 'in': 'path', 'required': true, 'schema': _int},
      ],
      'delete': _op(
        'Usunięcie członka (właściciel) albo odejście z projektu',
        errors: [403, 404, 409],
      ),
    },
    '$apiPrefix/projects/{id}/changes': {
      'parameters': [_idParam],
      'get': _op(
        'Synchronizacja: zmiany od numeru since albo pełny stan',
        params: [
          _query('since', {'type': 'integer', 'minimum': 0}),
        ],
        ok: _ref('ProjectChanges'),
        errors: [400, 404],
      ),
    },
    '$apiPrefix/projects/{id}/events': {
      'parameters': [_idParam],
      'get': _op(
        'Zmiany na żywo jako Server-Sent Events; wznowienie: Last-Event-ID',
        raw: {
          '200': {
            'description': 'Strumień zdarzeń bez końca',
            'content': {
              'text/event-stream': {
                'schema': {'type': 'string'},
              },
            },
          },
        },
        errors: [400, 404],
      ),
    },
    '$apiPrefix/projects/{id}/tasks': {
      'parameters': [_idParam],
      'get': _op(
        'Zadania projektu, stronicowane kursorem',
        params: [
          _query('done', {'type': 'boolean'}),
          _query('q', {'type': 'string', 'maxLength': 100}),
          _query('cursor', {'type': 'string'}),
          _query('limit', {'type': 'integer', 'minimum': 1, 'maximum': 100}),
        ],
        ok: _ref('TaskPage'),
        errors: [400, 404],
      ),
      'post': _op(
        'Nowe zadanie',
        body: 'NewTask',
        created: 'Task',
        errors: [404, 422],
      ),
    },
    '$apiPrefix/tasks/{id}': {
      'parameters': [_idParam],
      'get': _op('Jedno zadanie', ok: _ref('Task'), errors: [404]),
      'patch': _op(
        'Zmiana części pól zadania',
        body: 'TaskPatch',
        ok: _ref('Task'),
        errors: [404, 409, 422],
      ),
      'delete': _op('Usunięcie zadania', errors: [404]),
    },
    '$apiPrefix/tasks/{id}/attachments': {
      'parameters': [_idParam],
      'get': _op('Załączniki zadania', ok: _arrayOf('Attachment')),
      'post': _op(
        'Dołączenie pliku (obraz albo PDF) w polu file',
        multipart: true,
        created: 'Attachment',
        errors: [400, 404, 413, 415, 422],
      ),
    },
    '$apiPrefix/tasks/{id}/attachments/{name}': {
      'parameters': [_idParam, _nameParam],
      'get': _op(
        'Treść załącznika',
        raw: {
          '200': {
            'description': 'Plik',
            'content': {
              'application/octet-stream': {
                'schema': {'type': 'string', 'format': 'binary'},
              },
            },
          },
        },
        errors: [404],
      ),
    },
    '$apiPrefix/tasks/{id}/attachments/{name}/thumbnail': {
      'parameters': [_idParam, _nameParam],
      'get': _op(
        'Miniatura obrazu (JPEG)',
        raw: {
          '200': {
            'description': 'Miniatura',
            'content': {
              'image/jpeg': {
                'schema': {'type': 'string', 'format': 'binary'},
              },
            },
          },
        },
        errors: [404],
      ),
    },
  },
  'components': {
    'securitySchemes': {
      'bearer': {'type': 'http', 'scheme': 'bearer', 'bearerFormat': 'JWT'},
    },
    'schemas': {
      'Credentials': _object({'email': _string, 'password': _string}),
      'LoginRequest': _object(
        {'email': _string, 'password': _string, 'device': _string},
        required: ['email', 'password'],
      ),
      'RefreshRequest': _object({'refreshToken': _string}),
      'TokenPair': _object({
        'tokenType': _string,
        'accessToken': _string,
        'refreshToken': _string,
        'expiresIn': _int,
      }),
      'SessionInfo': _object({
        'id': _int,
        'device': _string,
        'createdAt': _dateTime,
        'lastUsedAt': _dateTime,
        'current': {'type': 'boolean'},
      }),
      'Project': _object({
        'id': _int,
        'name': _string,
        'createdAt': _dateTime,
        'role': _role,
      }),
      'Member': _object({'userId': _int, 'email': _string, 'role': _role}),
      'MemberRequest': _object({'email': _string, 'role': _role}),
      'NewProject': _object({
        'name': {..._string, 'maxLength': maxProjectNameLength},
      }),
      'Task': _object({
        'id': _int,
        'projectId': _int,
        'title': _string,
        'done': {'type': 'boolean'},
        'due': {
          'type': ['string', 'null'],
          'format': 'date-time',
        },
        'version': _int,
        'updatedAt': _dateTime,
      }),
      'NewTask': _object(
        {
          'title': {..._string, 'maxLength': maxTaskTitleLength},
          'due': _dateTime,
        },
        required: ['title'],
      ),
      'TaskPatch': _object({
        'title': {..._string, 'maxLength': maxTaskTitleLength},
        'done': {'type': 'boolean'},
        'due': {
          'type': ['string', 'null'],
          'format': 'date-time',
          'description': 'null usuwa termin, brak pola = bez zmian',
        },
        'version': {
          ..._int,
          'description': 'wersja, którą klient widział; inna aktualna = 409',
        },
      }, required: []),
      'TaskPage': _object({
        'items': _arrayOf('Task'),
        'nextCursor': {
          'type': ['string', 'null'],
        },
      }),
      'TokenConfirmation': _object(
        {'token': _string, 'password': _string},
        required: ['token'],
      ),
      'PasswordResetRequest': _object({'email': _string}),
      'AuditEntry': _object(
        {'at': _dateTime, 'action': _string, 'target': _string, 'ip': _string},
        required: ['at', 'action'],
      ),
      'Device': _object({
        'id': _int,
        'kind': _deviceKind,
        'address': _string,
        'createdAt': _dateTime,
      }),
      'NewDevice': _object(
        {'kind': _deviceKind, 'address': _string},
        required: ['kind'],
      ),
      'DeviceRegistration': _object({
        'device': _ref('Device'),
        'secret': _string,
      }),
      'Attachment': _object({
        'name': _string,
        'size': _int,
        'contentType': _string,
        'hasThumbnail': {'type': 'boolean'},
      }),
      'ProjectChanges': _object(
        {
          'lastSeq': _int,
          'snapshot': _arrayOf('Task'),
          'changes': {
            'type': 'array',
            'items': {
              'type': 'object',
              'description': 'wiadomość taskChanged z kanału na żywo',
            },
          },
          'hasMore': {'type': 'boolean'},
        },
        required: ['lastSeq'],
      ),
      'Problem': _object(
        {
          'type': _string,
          'title': _string,
          'status': _int,
          'detail': _string,
          'errors': {
            'type': 'array',
            'items': _object({'field': _string, 'message': _string}),
          },
          'requestId': _string,
        },
        required: ['title', 'status'],
      ),
    },
  },
};

const _int = {'type': 'integer'};
const _role = {
  'type': 'string',
  'enum': ['viewer', 'editor', 'owner'],
};
const _string = {'type': 'string'};
const _dateTime = {'type': 'string', 'format': 'date-time'};

const _idParam = {'name': 'id', 'in': 'path', 'required': true, 'schema': _int};
const _nameParam = {
  'name': 'name',
  'in': 'path',
  'required': true,
  'schema': _string,
};
const _deviceKind = {
  'type': 'string',
  'enum': ['webhook', 'file'],
};

Map<String, Object?> _ref(String schema) => {
  r'$ref': '#/components/schemas/$schema',
};

Map<String, Object?> _arrayOf(String schema) => {
  'type': 'array',
  'items': _ref(schema),
};

Map<String, Object?> _query(String name, Map<String, Object?> schema) => {
  'name': name,
  'in': 'query',
  'schema': schema,
};

/// Obiekt JSON; domyślnie wszystkie pola są wymagane.
Map<String, Object?> _object(
  Map<String, Object?> properties, {
  List<String>? required,
}) => {
  'type': 'object',
  'properties': properties,
  'required': required ?? properties.keys.toList(),
};

Map<String, Object?> _op(
  String summary, {
  List<Map<String, Object?>> params = const [],
  String? body,
  Map<String, Object?>? ok,
  String? created,
  bool accepted = false,
  List<int> errors = const [],
  bool public = false,
  bool multipart = false,
  Map<String, Object?> raw = const {},
}) {
  Map<String, Object?> json(Object? schema) => {
    'content': {
      'application/json': {'schema': schema},
    },
  };
  return {
    'summary': summary,
    if (public) 'security': <Object>[],
    if (params.isNotEmpty) 'parameters': params,
    if (body != null) 'requestBody': {'required': true, ...json(_ref(body))},
    if (multipart)
      'requestBody': {
        'required': true,
        'content': {
          'multipart/form-data': {
            'schema': _object({
              'file': {'type': 'string', 'format': 'binary'},
            }),
          },
        },
      },
    'responses': {
      ...raw,
      if (ok != null) '200': {'description': 'OK', ...json(ok)},
      if (created != null)
        '201': {'description': 'Utworzono', ...json(_ref(created))},
      if (accepted) '202': {'description': 'Przyjęto'},
      if (ok == null && created == null && !accepted && raw.isEmpty)
        '204': {'description': 'Bez treści'},
      // 400 (zepsuty JSON) i 415 (zły typ treści) zwraca `readBody`, więc
      // dotyczą każdej operacji z treścią.
      for (final status in {
        if (body != null) ...[400, 415],
        ...errors,
      })
        '$status': {
          'description': 'Błąd',
          'content': {
            problemContentType: {'schema': _ref('Problem')},
          },
        },
    },
  };
}
