// Plik: packages/taskboard_app/lib/src/login_screen.dart
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:taskboard_shared/taskboard_shared.dart';

import 'app.dart';
import 'projects_screen.dart';

class LoginScreen extends StatefulWidget {
  final TaskboardApi api;
  final Connect connect;

  const LoginScreen({super.key, required this.api, required this.connect});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  var _busy = false;

  Future<void> _login() async {
    setState(() => _busy = true);
    try {
      await widget.api.login(
        LoginRequest(
          Credentials(email: _email.text.trim(), password: _password.text),
          device: 'Flutter (${kIsWeb ? 'web' : defaultTargetPlatform.name})',
        ),
      );
      if (!mounted) return;
      await Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) =>
              ProjectsScreen(api: widget.api, connect: widget.connect),
        ),
      );
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Logowanie')),
    body: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 360),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              key: const Key('email'),
              controller: _email,
              decoration: const InputDecoration(labelText: 'E-mail'),
              keyboardType: TextInputType.emailAddress,
            ),
            TextField(
              key: const Key('password'),
              controller: _password,
              decoration: const InputDecoration(labelText: 'Hasło'),
              obscureText: true,
              onSubmitted: (_) => _login(),
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: _busy ? null : _login,
              child: const Text('Zaloguj'),
            ),
          ],
        ),
      ),
    ),
  );
}
