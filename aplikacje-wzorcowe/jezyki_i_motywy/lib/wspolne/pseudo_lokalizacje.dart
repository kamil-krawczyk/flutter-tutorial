// Wygenerowane przez tool/generuj_pseudo.dart. Nie edytuj ręcznie.
import '../l10n/app_localizations.dart';
import 'pseudo.dart';

/// Teksty z [baza] po pseudolokalizacji.
class PseudoLokalizacje extends AppLocalizations {
  PseudoLokalizacje(this.baza) : super(baza.localeName);

  final AppLocalizations baza;

  @override
  String get tytulAplikacji => pseudo(baza.tytulAplikacji);

  @override
  String get startPowitanie => pseudo(baza.startPowitanie);

  @override
  String get wyborTytul => pseudo(baza.wyborTytul);

  @override
  String get wyborPreferowane => pseudo(baza.wyborPreferowane);

  @override
  String get wyborWymuszony => pseudo(baza.wyborWymuszony);

  @override
  String get wyborBrak => pseudo(baza.wyborBrak);

  @override
  String get wyborObslugiwane => pseudo(baza.wyborObslugiwane);

  @override
  String get wyborWybrany => pseudo(baza.wyborWybrany);

  @override
  String get wyborJezykTekstow => pseudo(baza.wyborJezykTekstow);

  @override
  String get wyborData => pseudo(baza.wyborData);

  @override
  String get arbTytul => pseudo(baza.arbTytul);

  @override
  String get arbSekcjaZdarzenia => pseudo(baza.arbSekcjaZdarzenia);

  @override
  String get arbSekcjaCzas => pseudo(baza.arbSekcjaCzas);

  @override
  String get arbSekcjaProjekt => pseudo(baza.arbSekcjaProjekt);

  @override
  String arbZamknalProjekt(String kto, String rodzaj, String projekt) =>
      pseudo(baza.arbZamknalProjekt(kto, rodzaj, projekt));

  @override
  String arbDodalZadania(String kto, String rodzaj, int liczba) =>
      pseudo(baza.arbDodalZadania(kto, rodzaj, liczba));

  @override
  String arbCzasPracy(num godziny) => pseudo(baza.arbCzasPracy(godziny));

  @override
  String arbOstatniaZmiana(DateTime kiedy) =>
      pseudo(baza.arbOstatniaZmiana(kiedy));

  @override
  String arbBudzet(int kwota) => pseudo(baza.arbBudzet(kwota));

  @override
  String arbUkonczono(int ukonczone, int wszystkie) =>
      pseudo(baza.arbUkonczono(ukonczone, wszystkie));

  @override
  String get formatyTytul => pseudo(baza.formatyTytul);

  @override
  String get formatySekcjaDaty => pseudo(baza.formatySekcjaDaty);

  @override
  String get formatySekcjaKiedy => pseudo(baza.formatySekcjaKiedy);

  @override
  String get formatySekcjaLiczby => pseudo(baza.formatySekcjaLiczby);

  @override
  String get formatySekcjaTekst => pseudo(baza.formatySekcjaTekst);

  @override
  String get formatyDataPelna => pseudo(baza.formatyDataPelna);

  @override
  String get formatyDataKrotka => pseudo(baza.formatyDataKrotka);

  @override
  String get formatyMiesiac => pseudo(baza.formatyMiesiac);

  @override
  String get formatyGodzinaIntl => pseudo(baza.formatyGodzinaIntl);

  @override
  String get formatyGodzinaMaterial => pseudo(baza.formatyGodzinaMaterial);

  @override
  String get formatyUtcBezZmiany => pseudo(baza.formatyUtcBezZmiany);

  @override
  String get formatyUtcLokalnie => pseudo(baza.formatyUtcLokalnie);

  @override
  String get formatyPrzedChwila => pseudo(baza.formatyPrzedChwila);

  @override
  String formatyMinutTemu(int minuty) => pseudo(baza.formatyMinutTemu(minuty));

  @override
  String formatyGodzinTemu(int godziny) =>
      pseudo(baza.formatyGodzinTemu(godziny));

  @override
  String formatyDniTemu(int dni) => pseudo(baza.formatyDniTemu(dni));

  @override
  String get formatyWczoraj => pseudo(baza.formatyWczoraj);

  @override
  String get formatyLiczba => pseudo(baza.formatyLiczba);

  @override
  String get formatyProcent => pseudo(baza.formatyProcent);

  @override
  String get formatyKwotaPln => pseudo(baza.formatyKwotaPln);

  @override
  String get formatyKwotaEur => pseudo(baza.formatyKwotaEur);

  @override
  String get formatyKompakt => pseudo(baza.formatyKompakt);

  @override
  String get formatySortowanieKod => pseudo(baza.formatySortowanieKod);

  @override
  String get formatySortowaniePolskie => pseudo(baza.formatySortowaniePolskie);

  @override
  String get formatyWielkie => pseudo(baza.formatyWielkie);

  @override
  String get przelaczTytul => pseudo(baza.przelaczTytul);

  @override
  String get przelaczJakWSystemie => pseudo(baza.przelaczJakWSystemie);

  @override
  String przelaczTeraz(String jezyk) => pseudo(baza.przelaczTeraz(jezyk));

  @override
  String get przelaczNazwaJezyka => pseudo(baza.przelaczNazwaJezyka);

  @override
  String przelaczJezyk(String kod) => pseudo(baza.przelaczJezyk(kod));

  @override
  String get przelaczNotatka => pseudo(baza.przelaczNotatka);

  @override
  String get przelaczPodglad => pseudo(baza.przelaczPodglad);

  @override
  String get przelaczSekcjaStan => pseudo(baza.przelaczSekcjaStan);

  @override
  String get przelaczJezykiSystemu => pseudo(baza.przelaczJezykiSystemu);

  @override
  String get przelaczWybrany => pseudo(baza.przelaczWybrany);

  @override
  String get przelaczIntl => pseudo(baza.przelaczIntl);

  @override
  String get rtlTytul => pseudo(baza.rtlTytul);

  @override
  String get rtlSekcjaLiczbaMnoga => pseudo(baza.rtlSekcjaLiczbaMnoga);

  @override
  String get rtlSekcjaUklad => pseudo(baza.rtlSekcjaUklad);

  @override
  String get rtlFizyczny => pseudo(baza.rtlFizyczny);

  @override
  String get rtlLogiczny => pseudo(baza.rtlLogiczny);

  @override
  String get rtlSekcjaIkony => pseudo(baza.rtlSekcjaIkony);

  @override
  String get rtlOdbita => pseudo(baza.rtlOdbita);

  @override
  String get rtlNieOdbita => pseudo(baza.rtlNieOdbita);

  @override
  String get rtlSekcjaTekst => pseudo(baza.rtlSekcjaTekst);

  @override
  String get rtlBezIzolacji => pseudo(baza.rtlBezIzolacji);

  @override
  String get rtlZIzolacja => pseudo(baza.rtlZIzolacja);

  @override
  String get rtlSekcjaCyfry => pseudo(baza.rtlSekcjaCyfry);

  @override
  String get webTytul => pseudo(baza.webTytul);

  @override
  String webTytulKarty(String ekran) => pseudo(baza.webTytulKarty(ekran));

  @override
  String get webAdres => pseudo(baza.webAdres);

  @override
  String get webJezykiPrzegladarki => pseudo(baza.webJezykiPrzegladarki);

  @override
  String get webBrakStrony => pseudo(baza.webBrakStrony);

  @override
  String get webDoStartu => pseudo(baza.webDoStartu);

  @override
  String get procesTytul => pseudo(baza.procesTytul);

  @override
  String procesBrakuje(int liczba) => pseudo(baza.procesBrakuje(liczba));

  @override
  String get procesOdrzuc => pseudo(baza.procesOdrzuc);

  @override
  String get procesSzkic => pseudo(baza.procesSzkic);

  @override
  String get procesWyslij => pseudo(baza.procesWyslij);

  @override
  String get serwerTytul => pseudo(baza.serwerTytul);

  @override
  String get serwerPowitanie => pseudo(baza.serwerPowitanie);

  @override
  String serwerZrodlo(String zrodlo, int wersja) =>
      pseudo(baza.serwerZrodlo(zrodlo, wersja));

  @override
  String serwerOdrzucone(int liczba) => pseudo(baza.serwerOdrzucone(liczba));

  @override
  String serwerPochodzenie(String klucz, String zrodlo) =>
      pseudo(baza.serwerPochodzenie(klucz, zrodlo));

  @override
  String get anatomiaTytul => pseudo(baza.anatomiaTytul);

  @override
  String get anatomiaWariant => pseudo(baza.anatomiaWariant);

  @override
  String anatomiaKontrast(double poziom) =>
      pseudo(baza.anatomiaKontrast(poziom));

  @override
  String get anatomiaPodglad => pseudo(baza.anatomiaPodglad);

  @override
  String get anatomiaZapisz => pseudo(baza.anatomiaZapisz);

  @override
  String get anatomiaSzkic => pseudo(baza.anatomiaSzkic);

  @override
  String get anatomiaAnuluj => pseudo(baza.anatomiaAnuluj);

  @override
  String get anatomiaNiedostepny => pseudo(baza.anatomiaNiedostepny);

  @override
  String get tokenyTytul => pseudo(baza.tokenyTytul);

  @override
  String tokenyStatus(String status) => pseudo(baza.tokenyStatus(status));

  @override
  String get animacjaTytul => pseudo(baza.animacjaTytul);

  @override
  String get animacjaJasny => pseudo(baza.animacjaJasny);

  @override
  String get animacjaCiemny => pseudo(baza.animacjaCiemny);

  @override
  String get animacjaSystem => pseudo(baza.animacjaSystem);

  @override
  String get animacjaBezAnimacji => pseudo(baza.animacjaBezAnimacji);

  @override
  String get akcentTytul => pseudo(baza.akcentTytul);

  @override
  String get akcentKolory => pseudo(baza.akcentKolory);

  @override
  String akcentKolor(String nazwa) => pseudo(baza.akcentKolor(nazwa));

  @override
  String akcentWlasnyKolor(String kod) => pseudo(baza.akcentWlasnyKolor(kod));

  @override
  String get akcentWlasny => pseudo(baza.akcentWlasny);

  @override
  String get akcentSystem => pseudo(baza.akcentSystem);

  @override
  String get akcentSystemBrak => pseudo(baza.akcentSystemBrak);

  @override
  String get akcentWariant => pseudo(baza.akcentWariant);

  @override
  String akcentNazwaWariantu(String wariant) =>
      pseudo(baza.akcentNazwaWariantu(wariant));

  @override
  String get akcentKontrast => pseudo(baza.akcentKontrast);

  @override
  String akcentPoziom(String poziom) => pseudo(baza.akcentPoziom(poziom));

  @override
  String get akcentBezBarwy => pseudo(baza.akcentBezBarwy);

  @override
  String akcentSlabyKontrast(String motyw,
    String para,
    double wartosc,
    double prog,) =>
      pseudo(baza.akcentSlabyKontrast(motyw, para, wartosc, prog));

  @override
  String get akcentPodglad => pseudo(baza.akcentPodglad);

  @override
  String get akcentDialogTytul => pseudo(baza.akcentDialogTytul);

  @override
  String get akcentOdcien => pseudo(baza.akcentOdcien);

  @override
  String get akcentNasycenie => pseudo(baza.akcentNasycenie);

  @override
  String get akcentJasnosc => pseudo(baza.akcentJasnosc);

  @override
  String get skorkiTytul => pseudo(baza.skorkiTytul);

  @override
  String get skorkiWybor => pseudo(baza.skorkiWybor);

  @override
  String get skorkiPaletaUzytkownika => pseudo(baza.skorkiPaletaUzytkownika);

  @override
  String skorkiStalaPaleta(String kolor) =>
      pseudo(baza.skorkiStalaPaleta(kolor));

  @override
  String get skorkiZAdresu => pseudo(baza.skorkiZAdresu);

  @override
  String get skorkiAdres => pseudo(baza.skorkiAdres);

  @override
  String get skorkiWczytaj => pseudo(baza.skorkiWczytaj);

  @override
  String skorkiBlad(String kod, String pole) =>
      pseudo(baza.skorkiBlad(kod, pole));

  @override
  String get skorkiPodglad => pseudo(baza.skorkiPodglad);

  @override
  String get skorkiSzukaj => pseudo(baza.skorkiSzukaj);

  @override
  String get dostepnoscTytul => pseudo(baza.dostepnoscTytul);

  @override
  String get dostepnoscRozmiarTekstu => pseudo(baza.dostepnoscRozmiarTekstu);

  @override
  String get dostepnoscJakWSystemie => pseudo(baza.dostepnoscJakWSystemie);

  @override
  String get dostepnoscWysokiKontrast => pseudo(baza.dostepnoscWysokiKontrast);

  @override
  String get dostepnoscWysokiKontrastOpis =>
      pseudo(baza.dostepnoscWysokiKontrastOpis);

  @override
  String get dostepnoscPogrubienie => pseudo(baza.dostepnoscPogrubienie);

  @override
  String get dostepnoscStan => pseudo(baza.dostepnoscStan);

  @override
  String dostepnoscPorownanie(String wSystemie, String wAplikacji) =>
      pseudo(baza.dostepnoscPorownanie(wSystemie, wAplikacji));

  @override
  String dostepnoscTakNie(String wartosc) =>
      pseudo(baza.dostepnoscTakNie(wartosc));

  @override
  String get dostepnoscPodglad => pseudo(baza.dostepnoscPodglad);

  @override
  String get goldenTytul => pseudo(baza.goldenTytul);
}
