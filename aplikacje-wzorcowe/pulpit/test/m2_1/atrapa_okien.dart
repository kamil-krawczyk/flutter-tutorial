import 'package:file_selector_platform_interface/file_selector_platform_interface.dart';
import 'package:flutter_test/flutter_test.dart';

/// Jedno pytanie notatnika do okna dialogowego.
typedef Pytanie = ({
  String metoda,
  List<XTypeGroup>? typy,
  String? katalog,
  String? przycisk,
  String? nazwa,
});

/// Atrapa okien dialogowych systemu: zapamiętuje pytania notatnika
/// i odpowiada ścieżką [odpowiedz] (null to Anuluj).
class AtrapaOkien extends FileSelectorPlatform {
  AtrapaOkien(this.odpowiedz);

  final String? odpowiedz;
  final pytania = <Pytanie>[];

  @override
  Future<XFile?> openFile({
    List<XTypeGroup>? acceptedTypeGroups,
    String? initialDirectory,
    String? confirmButtonText,
  }) async {
    pytania.add((
      metoda: 'openFile',
      typy: acceptedTypeGroups,
      katalog: initialDirectory,
      przycisk: confirmButtonText,
      nazwa: null,
    ));
    return odpowiedz == null ? null : XFile(odpowiedz!);
  }

  @override
  Future<FileSaveLocation?> getSaveLocation({
    List<XTypeGroup>? acceptedTypeGroups,
    SaveDialogOptions options = const SaveDialogOptions(),
  }) async {
    pytania.add((
      metoda: 'getSaveLocation',
      typy: acceptedTypeGroups,
      katalog: options.initialDirectory,
      przycisk: options.confirmButtonText,
      nazwa: options.suggestedName,
    ));
    return odpowiedz == null ? null : FileSaveLocation(odpowiedz!);
  }

  @override
  Future<String?> getDirectoryPathWithOptions(FileDialogOptions options) async {
    pytania.add((
      metoda: 'getDirectoryPath',
      typy: null,
      katalog: options.initialDirectory,
      przycisk: options.confirmButtonText,
      nazwa: null,
    ));
    return odpowiedz;
  }
}

/// Podstawia atrapę za implementację file_selector na czas testu.
AtrapaOkien atrapaOkien(String? odpowiedz) {
  final oryginal = FileSelectorPlatform.instance;
  final atrapa = AtrapaOkien(odpowiedz);
  FileSelectorPlatform.instance = atrapa;
  addTearDown(() => FileSelectorPlatform.instance = oryginal);
  return atrapa;
}
