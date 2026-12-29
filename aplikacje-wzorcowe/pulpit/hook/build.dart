import 'package:code_assets/code_assets.dart';
import 'package:hooks/hooks.dart';
import 'package:native_toolchain_c/native_toolchain_c.dart';

/// Hak budowania (moduł 3.2): kompiluje src/statystyki.c do biblioteki
/// dynamicznej i zgłasza ją jako zasób kodu package:pulpit/statystyki.
void main(List<String> args) async {
  await build(args, (input, output) async {
    if (!input.config.buildCodeAssets) return;
    await CBuilder.library(
      name: 'statystyki',
      assetName: 'statystyki',
      sources: ['src/statystyki.c'],
      includes: ['src'],
      flags: ['-Wall', '-Wextra'],
      frameworks: [], // czysty C: bez Foundation na macOS
    ).run(input: input, output: output);
  });
}
