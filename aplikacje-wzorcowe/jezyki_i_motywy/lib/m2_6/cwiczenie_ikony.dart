import 'package:material_ui/material_ui.dart';

/// Ćwiczenie 3: ikony rosną razem z tekstem.
ThemeData zIkonamiRosnacymi(ThemeData motyw) => motyw.copyWith(
  iconTheme: motyw.iconTheme.copyWith(applyTextScaling: true),
  primaryIconTheme: motyw.primaryIconTheme.copyWith(applyTextScaling: true),
);
