// Wygenerowane przez tool/generuj_pseudo.dart. Nie edytuj ręcznie.
// dart format off
import '../l10n/app_localizations.dart';
import 'paczka_tekstow.dart';

/// Klucze, które może nadpisać serwer, i ich argumenty.
const parametryTekstow = <String, List<String>>{
  'tytulAplikacji': [],
  'startPowitanie': [],
  'wyborTytul': [],
  'wyborPreferowane': [],
  'wyborWymuszony': [],
  'wyborBrak': [],
  'wyborObslugiwane': [],
  'wyborWybrany': [],
  'wyborJezykTekstow': [],
  'wyborData': [],
  'arbTytul': [],
  'arbSekcjaZdarzenia': [],
  'arbSekcjaCzas': [],
  'arbSekcjaProjekt': [],
  'arbZamknalProjekt': ['kto', 'rodzaj', 'projekt'],
  'arbDodalZadania': ['kto', 'rodzaj', 'liczba'],
  'arbUkonczono': ['ukonczone', 'wszystkie'],
  'formatyTytul': [],
  'formatySekcjaDaty': [],
  'formatySekcjaKiedy': [],
  'formatySekcjaLiczby': [],
  'formatySekcjaTekst': [],
  'formatyDataPelna': [],
  'formatyDataKrotka': [],
  'formatyMiesiac': [],
  'formatyGodzinaIntl': [],
  'formatyGodzinaMaterial': [],
  'formatyUtcBezZmiany': [],
  'formatyUtcLokalnie': [],
  'formatyPrzedChwila': [],
  'formatyMinutTemu': ['minuty'],
  'formatyGodzinTemu': ['godziny'],
  'formatyDniTemu': ['dni'],
  'formatyWczoraj': [],
  'formatyLiczba': [],
  'formatyProcent': [],
  'formatyKwotaPln': [],
  'formatyKwotaEur': [],
  'formatyKompakt': [],
  'formatySortowanieKod': [],
  'formatySortowaniePolskie': [],
  'formatyWielkie': [],
  'przelaczTytul': [],
  'przelaczJakWSystemie': [],
  'przelaczTeraz': ['jezyk'],
  'przelaczNazwaJezyka': [],
  'przelaczJezyk': ['kod'],
  'przelaczNotatka': [],
  'przelaczPodglad': [],
  'przelaczSekcjaStan': [],
  'przelaczJezykiSystemu': [],
  'przelaczWybrany': [],
  'przelaczIntl': [],
  'rtlTytul': [],
  'rtlSekcjaLiczbaMnoga': [],
  'rtlSekcjaUklad': [],
  'rtlFizyczny': [],
  'rtlLogiczny': [],
  'rtlSekcjaIkony': [],
  'rtlOdbita': [],
  'rtlNieOdbita': [],
  'rtlSekcjaTekst': [],
  'rtlBezIzolacji': [],
  'rtlZIzolacja': [],
  'rtlSekcjaCyfry': [],
  'webTytul': [],
  'webTytulKarty': ['ekran'],
  'webAdres': [],
  'webJezykiPrzegladarki': [],
  'webBrakStrony': [],
  'webDoStartu': [],
  'procesTytul': [],
  'procesBrakuje': ['liczba'],
  'procesOdrzuc': [],
  'procesSzkic': [],
  'procesWyslij': [],
  'serwerTytul': [],
  'serwerPowitanie': [],
  'serwerZrodlo': ['zrodlo', 'wersja'],
  'serwerOdrzucone': ['liczba'],
  'serwerPochodzenie': ['klucz', 'zrodlo'],
  'anatomiaTytul': [],
  'anatomiaWariant': [],
  'anatomiaPodglad': [],
  'anatomiaZapisz': [],
  'anatomiaSzkic': [],
  'anatomiaAnuluj': [],
  'anatomiaNiedostepny': [],
  'tokenyTytul': [],
  'tokenyStatus': ['status'],
  'animacjaTytul': [],
  'animacjaJasny': [],
  'animacjaCiemny': [],
  'animacjaSystem': [],
  'animacjaBezAnimacji': [],
  'akcentTytul': [],
  'akcentKolory': [],
  'akcentKolor': ['nazwa'],
  'akcentWlasnyKolor': ['kod'],
  'akcentWlasny': [],
  'akcentSystem': [],
  'akcentSystemBrak': [],
  'akcentWariant': [],
  'akcentNazwaWariantu': ['wariant'],
  'akcentKontrast': [],
  'akcentPoziom': ['poziom'],
  'akcentBezBarwy': [],
  'akcentPodglad': [],
  'akcentDialogTytul': [],
  'akcentOdcien': [],
  'akcentNasycenie': [],
  'akcentJasnosc': [],
  'skorkiTytul': [],
  'skorkiWybor': [],
  'skorkiPaletaUzytkownika': [],
  'skorkiStalaPaleta': ['kolor'],
  'skorkiZAdresu': [],
  'skorkiAdres': [],
  'skorkiWczytaj': [],
  'skorkiBlad': ['kod', 'pole'],
  'skorkiPodglad': [],
  'skorkiSzukaj': [],
  'dostepnoscTytul': [],
  'dostepnoscRozmiarTekstu': [],
  'dostepnoscJakWSystemie': [],
  'dostepnoscWysokiKontrast': [],
  'dostepnoscWysokiKontrastOpis': [],
  'dostepnoscPogrubienie': [],
  'dostepnoscStan': [],
  'dostepnoscPorownanie': ['wSystemie', 'wAplikacji'],
  'dostepnoscTakNie': ['wartosc'],
  'dostepnoscPodglad': [],
  'goldenTytul': [],
};

/// Teksty z [paczka], a gdy ich tam nie ma, z [baza].
class ZdalneLokalizacje extends AppLocalizations {
  ZdalneLokalizacje(this.baza, this.paczka) : super(baza.localeName);

  final AppLocalizations baza;
  final PaczkaTekstow paczka;

  @override
  String get tytulAplikacji =>
      paczka.tekst('tytulAplikacji', const {}) ?? baza.tytulAplikacji;

  @override
  String get startPowitanie =>
      paczka.tekst('startPowitanie', const {}) ?? baza.startPowitanie;

  @override
  String get wyborTytul =>
      paczka.tekst('wyborTytul', const {}) ?? baza.wyborTytul;

  @override
  String get wyborPreferowane =>
      paczka.tekst('wyborPreferowane', const {}) ?? baza.wyborPreferowane;

  @override
  String get wyborWymuszony =>
      paczka.tekst('wyborWymuszony', const {}) ?? baza.wyborWymuszony;

  @override
  String get wyborBrak =>
      paczka.tekst('wyborBrak', const {}) ?? baza.wyborBrak;

  @override
  String get wyborObslugiwane =>
      paczka.tekst('wyborObslugiwane', const {}) ?? baza.wyborObslugiwane;

  @override
  String get wyborWybrany =>
      paczka.tekst('wyborWybrany', const {}) ?? baza.wyborWybrany;

  @override
  String get wyborJezykTekstow =>
      paczka.tekst('wyborJezykTekstow', const {}) ?? baza.wyborJezykTekstow;

  @override
  String get wyborData =>
      paczka.tekst('wyborData', const {}) ?? baza.wyborData;

  @override
  String get arbTytul =>
      paczka.tekst('arbTytul', const {}) ?? baza.arbTytul;

  @override
  String get arbSekcjaZdarzenia =>
      paczka.tekst('arbSekcjaZdarzenia', const {}) ?? baza.arbSekcjaZdarzenia;

  @override
  String get arbSekcjaCzas =>
      paczka.tekst('arbSekcjaCzas', const {}) ?? baza.arbSekcjaCzas;

  @override
  String get arbSekcjaProjekt =>
      paczka.tekst('arbSekcjaProjekt', const {}) ?? baza.arbSekcjaProjekt;

  @override
  String arbZamknalProjekt(String kto, String rodzaj, String projekt) =>
      paczka.tekst('arbZamknalProjekt', {'kto': kto, 'rodzaj': rodzaj, 'projekt': projekt}) ?? baza.arbZamknalProjekt(kto, rodzaj, projekt);

  @override
  String arbDodalZadania(String kto, String rodzaj, int liczba) =>
      paczka.tekst('arbDodalZadania', {'kto': kto, 'rodzaj': rodzaj, 'liczba': liczba}) ?? baza.arbDodalZadania(kto, rodzaj, liczba);

  @override
  String arbCzasPracy(num godziny) => baza.arbCzasPracy(godziny);

  @override
  String arbOstatniaZmiana(DateTime kiedy) => baza.arbOstatniaZmiana(kiedy);

  @override
  String arbBudzet(int kwota) => baza.arbBudzet(kwota);

  @override
  String arbUkonczono(int ukonczone, int wszystkie) =>
      paczka.tekst('arbUkonczono', {'ukonczone': ukonczone, 'wszystkie': wszystkie}) ?? baza.arbUkonczono(ukonczone, wszystkie);

  @override
  String get formatyTytul =>
      paczka.tekst('formatyTytul', const {}) ?? baza.formatyTytul;

  @override
  String get formatySekcjaDaty =>
      paczka.tekst('formatySekcjaDaty', const {}) ?? baza.formatySekcjaDaty;

  @override
  String get formatySekcjaKiedy =>
      paczka.tekst('formatySekcjaKiedy', const {}) ?? baza.formatySekcjaKiedy;

  @override
  String get formatySekcjaLiczby =>
      paczka.tekst('formatySekcjaLiczby', const {}) ?? baza.formatySekcjaLiczby;

  @override
  String get formatySekcjaTekst =>
      paczka.tekst('formatySekcjaTekst', const {}) ?? baza.formatySekcjaTekst;

  @override
  String get formatyDataPelna =>
      paczka.tekst('formatyDataPelna', const {}) ?? baza.formatyDataPelna;

  @override
  String get formatyDataKrotka =>
      paczka.tekst('formatyDataKrotka', const {}) ?? baza.formatyDataKrotka;

  @override
  String get formatyMiesiac =>
      paczka.tekst('formatyMiesiac', const {}) ?? baza.formatyMiesiac;

  @override
  String get formatyGodzinaIntl =>
      paczka.tekst('formatyGodzinaIntl', const {}) ?? baza.formatyGodzinaIntl;

  @override
  String get formatyGodzinaMaterial =>
      paczka.tekst('formatyGodzinaMaterial', const {}) ?? baza.formatyGodzinaMaterial;

  @override
  String get formatyUtcBezZmiany =>
      paczka.tekst('formatyUtcBezZmiany', const {}) ?? baza.formatyUtcBezZmiany;

  @override
  String get formatyUtcLokalnie =>
      paczka.tekst('formatyUtcLokalnie', const {}) ?? baza.formatyUtcLokalnie;

  @override
  String get formatyPrzedChwila =>
      paczka.tekst('formatyPrzedChwila', const {}) ?? baza.formatyPrzedChwila;

  @override
  String formatyMinutTemu(int minuty) =>
      paczka.tekst('formatyMinutTemu', {'minuty': minuty}) ?? baza.formatyMinutTemu(minuty);

  @override
  String formatyGodzinTemu(int godziny) =>
      paczka.tekst('formatyGodzinTemu', {'godziny': godziny}) ?? baza.formatyGodzinTemu(godziny);

  @override
  String formatyDniTemu(int dni) =>
      paczka.tekst('formatyDniTemu', {'dni': dni}) ?? baza.formatyDniTemu(dni);

  @override
  String get formatyWczoraj =>
      paczka.tekst('formatyWczoraj', const {}) ?? baza.formatyWczoraj;

  @override
  String get formatyLiczba =>
      paczka.tekst('formatyLiczba', const {}) ?? baza.formatyLiczba;

  @override
  String get formatyProcent =>
      paczka.tekst('formatyProcent', const {}) ?? baza.formatyProcent;

  @override
  String get formatyKwotaPln =>
      paczka.tekst('formatyKwotaPln', const {}) ?? baza.formatyKwotaPln;

  @override
  String get formatyKwotaEur =>
      paczka.tekst('formatyKwotaEur', const {}) ?? baza.formatyKwotaEur;

  @override
  String get formatyKompakt =>
      paczka.tekst('formatyKompakt', const {}) ?? baza.formatyKompakt;

  @override
  String get formatySortowanieKod =>
      paczka.tekst('formatySortowanieKod', const {}) ?? baza.formatySortowanieKod;

  @override
  String get formatySortowaniePolskie =>
      paczka.tekst('formatySortowaniePolskie', const {}) ?? baza.formatySortowaniePolskie;

  @override
  String get formatyWielkie =>
      paczka.tekst('formatyWielkie', const {}) ?? baza.formatyWielkie;

  @override
  String get przelaczTytul =>
      paczka.tekst('przelaczTytul', const {}) ?? baza.przelaczTytul;

  @override
  String get przelaczJakWSystemie =>
      paczka.tekst('przelaczJakWSystemie', const {}) ?? baza.przelaczJakWSystemie;

  @override
  String przelaczTeraz(String jezyk) =>
      paczka.tekst('przelaczTeraz', {'jezyk': jezyk}) ?? baza.przelaczTeraz(jezyk);

  @override
  String get przelaczNazwaJezyka =>
      paczka.tekst('przelaczNazwaJezyka', const {}) ?? baza.przelaczNazwaJezyka;

  @override
  String przelaczJezyk(String kod) =>
      paczka.tekst('przelaczJezyk', {'kod': kod}) ?? baza.przelaczJezyk(kod);

  @override
  String get przelaczNotatka =>
      paczka.tekst('przelaczNotatka', const {}) ?? baza.przelaczNotatka;

  @override
  String get przelaczPodglad =>
      paczka.tekst('przelaczPodglad', const {}) ?? baza.przelaczPodglad;

  @override
  String get przelaczSekcjaStan =>
      paczka.tekst('przelaczSekcjaStan', const {}) ?? baza.przelaczSekcjaStan;

  @override
  String get przelaczJezykiSystemu =>
      paczka.tekst('przelaczJezykiSystemu', const {}) ?? baza.przelaczJezykiSystemu;

  @override
  String get przelaczWybrany =>
      paczka.tekst('przelaczWybrany', const {}) ?? baza.przelaczWybrany;

  @override
  String get przelaczIntl =>
      paczka.tekst('przelaczIntl', const {}) ?? baza.przelaczIntl;

  @override
  String get rtlTytul =>
      paczka.tekst('rtlTytul', const {}) ?? baza.rtlTytul;

  @override
  String get rtlSekcjaLiczbaMnoga =>
      paczka.tekst('rtlSekcjaLiczbaMnoga', const {}) ?? baza.rtlSekcjaLiczbaMnoga;

  @override
  String get rtlSekcjaUklad =>
      paczka.tekst('rtlSekcjaUklad', const {}) ?? baza.rtlSekcjaUklad;

  @override
  String get rtlFizyczny =>
      paczka.tekst('rtlFizyczny', const {}) ?? baza.rtlFizyczny;

  @override
  String get rtlLogiczny =>
      paczka.tekst('rtlLogiczny', const {}) ?? baza.rtlLogiczny;

  @override
  String get rtlSekcjaIkony =>
      paczka.tekst('rtlSekcjaIkony', const {}) ?? baza.rtlSekcjaIkony;

  @override
  String get rtlOdbita =>
      paczka.tekst('rtlOdbita', const {}) ?? baza.rtlOdbita;

  @override
  String get rtlNieOdbita =>
      paczka.tekst('rtlNieOdbita', const {}) ?? baza.rtlNieOdbita;

  @override
  String get rtlSekcjaTekst =>
      paczka.tekst('rtlSekcjaTekst', const {}) ?? baza.rtlSekcjaTekst;

  @override
  String get rtlBezIzolacji =>
      paczka.tekst('rtlBezIzolacji', const {}) ?? baza.rtlBezIzolacji;

  @override
  String get rtlZIzolacja =>
      paczka.tekst('rtlZIzolacja', const {}) ?? baza.rtlZIzolacja;

  @override
  String get rtlSekcjaCyfry =>
      paczka.tekst('rtlSekcjaCyfry', const {}) ?? baza.rtlSekcjaCyfry;

  @override
  String get webTytul =>
      paczka.tekst('webTytul', const {}) ?? baza.webTytul;

  @override
  String webTytulKarty(String ekran) =>
      paczka.tekst('webTytulKarty', {'ekran': ekran}) ?? baza.webTytulKarty(ekran);

  @override
  String get webAdres =>
      paczka.tekst('webAdres', const {}) ?? baza.webAdres;

  @override
  String get webJezykiPrzegladarki =>
      paczka.tekst('webJezykiPrzegladarki', const {}) ?? baza.webJezykiPrzegladarki;

  @override
  String get webBrakStrony =>
      paczka.tekst('webBrakStrony', const {}) ?? baza.webBrakStrony;

  @override
  String get webDoStartu =>
      paczka.tekst('webDoStartu', const {}) ?? baza.webDoStartu;

  @override
  String get procesTytul =>
      paczka.tekst('procesTytul', const {}) ?? baza.procesTytul;

  @override
  String procesBrakuje(int liczba) =>
      paczka.tekst('procesBrakuje', {'liczba': liczba}) ?? baza.procesBrakuje(liczba);

  @override
  String get procesOdrzuc =>
      paczka.tekst('procesOdrzuc', const {}) ?? baza.procesOdrzuc;

  @override
  String get procesSzkic =>
      paczka.tekst('procesSzkic', const {}) ?? baza.procesSzkic;

  @override
  String get procesWyslij =>
      paczka.tekst('procesWyslij', const {}) ?? baza.procesWyslij;

  @override
  String get serwerTytul =>
      paczka.tekst('serwerTytul', const {}) ?? baza.serwerTytul;

  @override
  String get serwerPowitanie =>
      paczka.tekst('serwerPowitanie', const {}) ?? baza.serwerPowitanie;

  @override
  String serwerZrodlo(String zrodlo, int wersja) =>
      paczka.tekst('serwerZrodlo', {'zrodlo': zrodlo, 'wersja': wersja}) ?? baza.serwerZrodlo(zrodlo, wersja);

  @override
  String serwerOdrzucone(int liczba) =>
      paczka.tekst('serwerOdrzucone', {'liczba': liczba}) ?? baza.serwerOdrzucone(liczba);

  @override
  String serwerPochodzenie(String klucz, String zrodlo) =>
      paczka.tekst('serwerPochodzenie', {'klucz': klucz, 'zrodlo': zrodlo}) ?? baza.serwerPochodzenie(klucz, zrodlo);

  @override
  String get anatomiaTytul =>
      paczka.tekst('anatomiaTytul', const {}) ?? baza.anatomiaTytul;

  @override
  String get anatomiaWariant =>
      paczka.tekst('anatomiaWariant', const {}) ?? baza.anatomiaWariant;

  @override
  String anatomiaKontrast(double poziom) => baza.anatomiaKontrast(poziom);

  @override
  String get anatomiaPodglad =>
      paczka.tekst('anatomiaPodglad', const {}) ?? baza.anatomiaPodglad;

  @override
  String get anatomiaZapisz =>
      paczka.tekst('anatomiaZapisz', const {}) ?? baza.anatomiaZapisz;

  @override
  String get anatomiaSzkic =>
      paczka.tekst('anatomiaSzkic', const {}) ?? baza.anatomiaSzkic;

  @override
  String get anatomiaAnuluj =>
      paczka.tekst('anatomiaAnuluj', const {}) ?? baza.anatomiaAnuluj;

  @override
  String get anatomiaNiedostepny =>
      paczka.tekst('anatomiaNiedostepny', const {}) ?? baza.anatomiaNiedostepny;

  @override
  String get tokenyTytul =>
      paczka.tekst('tokenyTytul', const {}) ?? baza.tokenyTytul;

  @override
  String tokenyStatus(String status) =>
      paczka.tekst('tokenyStatus', {'status': status}) ?? baza.tokenyStatus(status);

  @override
  String get animacjaTytul =>
      paczka.tekst('animacjaTytul', const {}) ?? baza.animacjaTytul;

  @override
  String get animacjaJasny =>
      paczka.tekst('animacjaJasny', const {}) ?? baza.animacjaJasny;

  @override
  String get animacjaCiemny =>
      paczka.tekst('animacjaCiemny', const {}) ?? baza.animacjaCiemny;

  @override
  String get animacjaSystem =>
      paczka.tekst('animacjaSystem', const {}) ?? baza.animacjaSystem;

  @override
  String get animacjaBezAnimacji =>
      paczka.tekst('animacjaBezAnimacji', const {}) ?? baza.animacjaBezAnimacji;

  @override
  String get akcentTytul =>
      paczka.tekst('akcentTytul', const {}) ?? baza.akcentTytul;

  @override
  String get akcentKolory =>
      paczka.tekst('akcentKolory', const {}) ?? baza.akcentKolory;

  @override
  String akcentKolor(String nazwa) =>
      paczka.tekst('akcentKolor', {'nazwa': nazwa}) ?? baza.akcentKolor(nazwa);

  @override
  String akcentWlasnyKolor(String kod) =>
      paczka.tekst('akcentWlasnyKolor', {'kod': kod}) ?? baza.akcentWlasnyKolor(kod);

  @override
  String get akcentWlasny =>
      paczka.tekst('akcentWlasny', const {}) ?? baza.akcentWlasny;

  @override
  String get akcentSystem =>
      paczka.tekst('akcentSystem', const {}) ?? baza.akcentSystem;

  @override
  String get akcentSystemBrak =>
      paczka.tekst('akcentSystemBrak', const {}) ?? baza.akcentSystemBrak;

  @override
  String get akcentWariant =>
      paczka.tekst('akcentWariant', const {}) ?? baza.akcentWariant;

  @override
  String akcentNazwaWariantu(String wariant) =>
      paczka.tekst('akcentNazwaWariantu', {'wariant': wariant}) ?? baza.akcentNazwaWariantu(wariant);

  @override
  String get akcentKontrast =>
      paczka.tekst('akcentKontrast', const {}) ?? baza.akcentKontrast;

  @override
  String akcentPoziom(String poziom) =>
      paczka.tekst('akcentPoziom', {'poziom': poziom}) ?? baza.akcentPoziom(poziom);

  @override
  String get akcentBezBarwy =>
      paczka.tekst('akcentBezBarwy', const {}) ?? baza.akcentBezBarwy;

  @override
  String akcentSlabyKontrast(String motyw,
    String para,
    double wartosc,
    double prog,) => baza.akcentSlabyKontrast(motyw, para, wartosc, prog);

  @override
  String get akcentPodglad =>
      paczka.tekst('akcentPodglad', const {}) ?? baza.akcentPodglad;

  @override
  String get akcentDialogTytul =>
      paczka.tekst('akcentDialogTytul', const {}) ?? baza.akcentDialogTytul;

  @override
  String get akcentOdcien =>
      paczka.tekst('akcentOdcien', const {}) ?? baza.akcentOdcien;

  @override
  String get akcentNasycenie =>
      paczka.tekst('akcentNasycenie', const {}) ?? baza.akcentNasycenie;

  @override
  String get akcentJasnosc =>
      paczka.tekst('akcentJasnosc', const {}) ?? baza.akcentJasnosc;

  @override
  String get skorkiTytul =>
      paczka.tekst('skorkiTytul', const {}) ?? baza.skorkiTytul;

  @override
  String get skorkiWybor =>
      paczka.tekst('skorkiWybor', const {}) ?? baza.skorkiWybor;

  @override
  String get skorkiPaletaUzytkownika =>
      paczka.tekst('skorkiPaletaUzytkownika', const {}) ?? baza.skorkiPaletaUzytkownika;

  @override
  String skorkiStalaPaleta(String kolor) =>
      paczka.tekst('skorkiStalaPaleta', {'kolor': kolor}) ?? baza.skorkiStalaPaleta(kolor);

  @override
  String get skorkiZAdresu =>
      paczka.tekst('skorkiZAdresu', const {}) ?? baza.skorkiZAdresu;

  @override
  String get skorkiAdres =>
      paczka.tekst('skorkiAdres', const {}) ?? baza.skorkiAdres;

  @override
  String get skorkiWczytaj =>
      paczka.tekst('skorkiWczytaj', const {}) ?? baza.skorkiWczytaj;

  @override
  String skorkiBlad(String kod, String pole) =>
      paczka.tekst('skorkiBlad', {'kod': kod, 'pole': pole}) ?? baza.skorkiBlad(kod, pole);

  @override
  String get skorkiPodglad =>
      paczka.tekst('skorkiPodglad', const {}) ?? baza.skorkiPodglad;

  @override
  String get skorkiSzukaj =>
      paczka.tekst('skorkiSzukaj', const {}) ?? baza.skorkiSzukaj;

  @override
  String get dostepnoscTytul =>
      paczka.tekst('dostepnoscTytul', const {}) ?? baza.dostepnoscTytul;

  @override
  String get dostepnoscRozmiarTekstu =>
      paczka.tekst('dostepnoscRozmiarTekstu', const {}) ?? baza.dostepnoscRozmiarTekstu;

  @override
  String get dostepnoscJakWSystemie =>
      paczka.tekst('dostepnoscJakWSystemie', const {}) ?? baza.dostepnoscJakWSystemie;

  @override
  String get dostepnoscWysokiKontrast =>
      paczka.tekst('dostepnoscWysokiKontrast', const {}) ?? baza.dostepnoscWysokiKontrast;

  @override
  String get dostepnoscWysokiKontrastOpis =>
      paczka.tekst('dostepnoscWysokiKontrastOpis', const {}) ?? baza.dostepnoscWysokiKontrastOpis;

  @override
  String get dostepnoscPogrubienie =>
      paczka.tekst('dostepnoscPogrubienie', const {}) ?? baza.dostepnoscPogrubienie;

  @override
  String get dostepnoscStan =>
      paczka.tekst('dostepnoscStan', const {}) ?? baza.dostepnoscStan;

  @override
  String dostepnoscPorownanie(String wSystemie, String wAplikacji) =>
      paczka.tekst('dostepnoscPorownanie', {'wSystemie': wSystemie, 'wAplikacji': wAplikacji}) ?? baza.dostepnoscPorownanie(wSystemie, wAplikacji);

  @override
  String dostepnoscTakNie(String wartosc) =>
      paczka.tekst('dostepnoscTakNie', {'wartosc': wartosc}) ?? baza.dostepnoscTakNie(wartosc);

  @override
  String get dostepnoscPodglad =>
      paczka.tekst('dostepnoscPodglad', const {}) ?? baza.dostepnoscPodglad;

  @override
  String get goldenTytul =>
      paczka.tekst('goldenTytul', const {}) ?? baza.goldenTytul;
}
