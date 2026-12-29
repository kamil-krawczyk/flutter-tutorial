// Plik: packages/taskboard_app/lib/src/projects_screen.dart
import 'package:material_ui/material_ui.dart';
import 'package:taskboard_shared/taskboard_shared.dart';

import 'app.dart';
import 'login_screen.dart';
import 'tasks_screen.dart';

class ProjectsScreen extends StatefulWidget {
  final TaskboardApi api;
  final Connect connect;

  const ProjectsScreen({super.key, required this.api, required this.connect});

  @override
  State<ProjectsScreen> createState() => _ProjectsScreenState();
}

class _ProjectsScreenState extends State<ProjectsScreen> {
  late Future<List<Project>> _projects = widget.api.listProjects();

  Future<void> _logout() async {
    try {
      await widget.api.logout();
    } catch (_) {
      // Wylogowanie lokalne i tak następuje: tokeny są już usunięte.
    }
    if (!mounted) return;
    await Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => LoginScreen(api: widget.api, connect: widget.connect),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Projekty'),
      actions: [
        IconButton(
          tooltip: 'Wyloguj',
          icon: const Icon(Icons.logout),
          onPressed: _logout,
        ),
      ],
    ),
    body: FutureBuilder(
      future: _projects,
      builder: (context, snapshot) => switch (snapshot) {
        AsyncSnapshot(:final List<Project> data) => RefreshIndicator(
          onRefresh: () async {
            setState(() => _projects = widget.api.listProjects());
            await _projects;
          },
          child: ListView(
            children: [
              for (final project in data)
                ListTile(
                  title: Text(project.name),
                  subtitle: Text('rola: ${project.role.name}'),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => TasksScreen(
                        api: widget.api,
                        connect: widget.connect,
                        project: project,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        AsyncSnapshot(:final Object error) => Center(child: Text('$error')),
        _ => const Center(child: CircularProgressIndicator()),
      },
    ),
  );
}
