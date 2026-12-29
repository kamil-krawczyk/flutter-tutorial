import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../m1_2/notatnik_z_menu.dart';
import '../wspolne/motyw.dart';

part 'akcent.g.dart';

/// Kanał z kodem natywnym: macos/Runner/KanalAkcentu.swift
/// i linux/runner/kanal_akcentu.cc.
const kanalAkcentu = MethodChannel('pulpit/akcent');
const zmianyAkcentu = EventChannel('pulpit/akcent/zmiany');

Color? _kolor(Object? argb) => argb is int ? Color(argb) : null;

/// Kolor akcentu systemu albo null, gdy system go nie podaje (albo
/// platforma nie ma kanału, np. web). Zmienia się na żywo.
@Riverpod(keepAlive: true)
Stream<Color?> akcentSystemu(Ref ref) async* {
  final int? teraz;
  try {
    teraz = await kanalAkcentu.invokeMethod<int>('pobierz');
  } on MissingPluginException {
    yield null; // nikt nie obsługuje kanału: zostaje kolor z motywu
    return;
  }
  yield _kolor(teraz);
  yield* zmianyAkcentu.receiveBroadcastStream().map(_kolor);
}

/// Notatnik w kolorze akcentu systemu, a bez niego w kolorach aplikacji.
class NotatnikZAkcentem extends ConsumerWidget {
  const NotatnikZAkcentem({super.key, required this.ekran});

  final Widget ekran;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final akcent = ref.watch(akcentSystemuProvider).value;
    return AplikacjaNotatnika(zrodlo: akcent ?? kolorZrodlowy, ekran: ekran);
  }
}
