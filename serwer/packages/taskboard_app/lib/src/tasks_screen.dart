// Plik: packages/taskboard_app/lib/src/tasks_screen.dart
import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:taskboard_shared/taskboard_shared.dart';

import 'app.dart';
import 'login_screen.dart';

/// Zadania projektu: stan z REST, potem zmiany na żywo (moduły 5.3–5.4).
class TasksScreen extends StatefulWidget {
  final TaskboardApi api;
  final Connect connect;
  final Project project;

  const TasksScreen({
    super.key,
    required this.api,
    required this.connect,
    required this.project,
  });

  @override
  State<TasksScreen> createState() => _TasksScreenState();
}

class _TasksScreenState extends State<TasksScreen> {
  final _tasks = <int, Task>{};
  final _newTitle = TextEditingController();
  late final LiveWatcher _watcher;
  StreamSubscription<LiveUpdate>? _updates;
  var _live = false;

  /// Zdarzenia, które przyszły w trakcie pobierania listy; `null`, gdy
  /// nic nie pobieramy.
  List<TaskChanged>? _missed;

  TaskboardApi get _api => widget.api;

  @override
  void initState() {
    super.initState();
    _watcher = LiveWatcher(_api, widget.project.id, connect: widget.connect);
    _updates = _watcher.updates.listen(_onUpdate);
    _reload();
  }

  @override
  void dispose() {
    _updates?.cancel();
    _watcher.stop();
    _newTitle.dispose();
    super.dispose();
  }

  Future<void> _reload() async {
    // Nowa lista zdarzeń oznacza też nowsze pobieranie: wynik starszego,
    // który przyjdzie później, pomijamy.
    final missed = _missed = [];
    try {
      final page = await _api.listTasks(widget.project.id, limit: 100);
      if (!mounted || !identical(missed, _missed)) return;
      setState(() {
        _tasks.clear();
        page.items.forEach(_put);
        missed.forEach(_apply); // odpowiedź mogła powstać przed nimi
      });
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (identical(missed, _missed)) _missed = null;
    }
  }

  void _apply(TaskChanged event) => switch (event.task) {
    null => _tasks.remove(event.taskId),
    final task => _put(task),
  };

  /// Zapisuje zadanie, chyba że mamy już nowszą wersję. Odpowiedź REST
  /// i zdarzenie na żywo przychodzą w dowolnej kolejności: starsza wersja
  /// nie może nadpisać nowszej.
  void _put(Task task) {
    if ((_tasks[task.id]?.version ?? 0) <= task.version) _tasks[task.id] = task;
  }

  void _onUpdate(LiveUpdate update) {
    switch (update) {
      case LiveConnected():
        setState(() => _live = true);
      case LiveTaskChanged(:final event):
        _missed?.add(event);
        setState(() => _apply(event));
      case LiveResyncNeeded():
        _reload();
      case LiveDisconnected():
        setState(() => _live = false);
      case LiveSessionEnded():
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute<void>(
            builder: (_) => LoginScreen(api: _api, connect: widget.connect),
          ),
          (_) => false,
        );
      case LiveAccessLost():
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Nie masz dostępu do tego projektu')),
        );
        Navigator.of(context).pop();
      case LiveUpgradeRequired():
        showUpgradeRequired(context);
    }
  }

  Future<void> _add() async {
    final title = _newTitle.text.trim();
    if (title.isEmpty) return;
    try {
      final task = await _api.createTask(
        widget.project.id,
        NewTask(title: title),
      );
      _newTitle.clear();
      setState(() => _put(task));
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  Future<void> _toggle(Task task) async {
    try {
      final updated = await _api.updateTask(
        task.id,
        TaskPatch(done: !task.done, version: task.version),
      );
      setState(() => _put(updated));
    } catch (e) {
      if (e is ApiException && e.status == 409) {
        // Ktoś zmienił zadanie przed nami (moduł 3.4): pokazujemy aktualny
        // stan, a użytkownik zdecyduje jeszcze raz.
        await _reload();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Ktoś właśnie zmienił to zadanie')),
          );
        }
      } else if (mounted) {
        showError(context, e);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final tasks = _tasks.values.toList()..sort((a, b) => a.id.compareTo(b.id));
    final canEdit = widget.project.role.includes(ProjectRole.editor);
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.project.name),
        actions: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Icon(
              _live ? Icons.cloud_done : Icons.cloud_off,
              semanticLabel: _live ? 'na żywo' : 'łączenie',
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          if (canEdit)
            Padding(
              padding: const EdgeInsets.all(8),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      key: const Key('new-task'),
                      controller: _newTitle,
                      decoration: const InputDecoration(
                        labelText: 'Nowe zadanie',
                      ),
                      onSubmitted: (_) => _add(),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Dodaj',
                    icon: const Icon(Icons.add),
                    onPressed: _add,
                  ),
                ],
              ),
            ),
          Expanded(
            child: ListView(
              children: [
                for (final task in tasks)
                  CheckboxListTile(
                    value: task.done,
                    title: Text(task.title),
                    onChanged: canEdit ? (_) => _toggle(task) : null,
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
