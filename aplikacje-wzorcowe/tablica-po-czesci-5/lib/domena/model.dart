/// Modele wspólne z serwerem. Reszta aplikacji bierze je stąd, a nie wprost
/// z taskboard_shared: ten plik decyduje, co z pakietu wspólnego widać.
/// Bez `Page`, bo Flutter ma własną klasę o tej nazwie.
library;

export 'package:taskboard_shared/taskboard_shared.dart'
    show
        ApiException,
        Attachment,
        Member,
        Problem,
        Project,
        ProjectRole,
        Task,
        TaskChanged,
        TaskPatch,
        maxTaskTitleLength;
