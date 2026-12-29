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
  String get serwerTytul => pseudo(baza.serwerTytul);

  @override
  String serwerAdres(String adres) => pseudo(baza.serwerAdres(adres));

  @override
  String get serwerPolaczono => pseudo(baza.serwerPolaczono);

  @override
  String serwerWersjaApi(int wersja) => pseudo(baza.serwerWersjaApi(wersja));

  @override
  String serwerCzas(DateTime czas) => pseudo(baza.serwerCzas(czas));

  @override
  String get serwerBrakPolaczenia => pseudo(baza.serwerBrakPolaczenia);

  @override
  String serwerBladOdpowiedzi(int status) =>
      pseudo(baza.serwerBladOdpowiedzi(status));

  @override
  String get serwerSprawdzPonownie => pseudo(baza.serwerSprawdzPonownie);

  @override
  String get odswiez => pseudo(baza.odswiez);

  @override
  String get sprobujPonownie => pseudo(baza.sprobujPonownie);

  @override
  String get bladSesjaWygasla => pseudo(baza.bladSesjaWygasla);

  @override
  String get logowanieTytul => pseudo(baza.logowanieTytul);

  @override
  String get logowanieEmail => pseudo(baza.logowanieEmail);

  @override
  String get logowanieHaslo => pseudo(baza.logowanieHaslo);

  @override
  String get logowanieZaloguj => pseudo(baza.logowanieZaloguj);

  @override
  String get logowanieZleDane => pseudo(baza.logowanieZleDane);

  @override
  String get projektyTytul => pseudo(baza.projektyTytul);

  @override
  String get projektyWyloguj => pseudo(baza.projektyWyloguj);

  @override
  String projektyZalogowanoJako(String email) =>
      pseudo(baza.projektyZalogowanoJako(email));

  @override
  String get projektyPusto => pseudo(baza.projektyPusto);

  @override
  String projektyRola(String rola) => pseudo(baza.projektyRola(rola));

  @override
  String get projektyBlad => pseudo(baza.projektyBlad);

  @override
  String get zadaniaNowe => pseudo(baza.zadaniaNowe);

  @override
  String get zadaniaDodaj => pseudo(baza.zadaniaDodaj);

  @override
  String get zadaniaUsun => pseudo(baza.zadaniaUsun);

  @override
  String get zadaniaWiecej => pseudo(baza.zadaniaWiecej);

  @override
  String get zadaniaPusto => pseudo(baza.zadaniaPusto);

  @override
  String get zadaniaBlad => pseudo(baza.zadaniaBlad);

  @override
  String get zadaniaKonflikt => pseudo(baza.zadaniaKonflikt);

  @override
  String get zadaniaBrakProjektu => pseudo(baza.zadaniaBrakProjektu);

  @override
  String get nawigacjaNieZnalezionoTytul =>
      pseudo(baza.nawigacjaNieZnalezionoTytul);

  @override
  String nawigacjaNieZnalezionoTresc(String adres) =>
      pseudo(baza.nawigacjaNieZnalezionoTresc(adres));

  @override
  String get nawigacjaDoProjektow => pseudo(baza.nawigacjaDoProjektow);

  @override
  String get bladNiepoprawneDane => pseudo(baza.bladNiepoprawneDane);

  @override
  String get bladZaStaraWersja => pseudo(baza.bladZaStaraWersja);

  @override
  String get bladBrakUprawnien => pseudo(baza.bladBrakUprawnien);

  @override
  String get bladNieZnaleziono => pseudo(baza.bladNieZnaleziono);

  @override
  String get bladZaDuzoZapytan => pseudo(baza.bladZaDuzoZapytan);

  @override
  String get bladSerwera => pseudo(baza.bladSerwera);

  @override
  String zadaniaTytulNiepoprawny(int max) =>
      pseudo(baza.zadaniaTytulNiepoprawny(max));

  @override
  String get aktualizacjaTytul => pseudo(baza.aktualizacjaTytul);

  @override
  String get aktualizacjaTresc => pseudo(baza.aktualizacjaTresc);

  @override
  String aktualizacjaTwojaWersja(String wersja) =>
      pseudo(baza.aktualizacjaTwojaWersja(wersja));

  @override
  String aktualizacjaWymaganaWersja(String wersja) =>
      pseudo(baza.aktualizacjaWymaganaWersja(wersja));

  @override
  String get zadaniaSynchronizuj => pseudo(baza.zadaniaSynchronizuj);

  @override
  String get zadaniaNiewyslane => pseudo(baza.zadaniaNiewyslane);

  @override
  String zadaniaOczekujace(int n) => pseudo(baza.zadaniaOczekujace(n));

  @override
  String get zadaniaKonflikty => pseudo(baza.zadaniaKonflikty);

  @override
  String get zadaniaNaZywo => pseudo(baza.zadaniaNaZywo);

  @override
  String get zadaniaBezPolaczenia => pseudo(baza.zadaniaBezPolaczenia);

  @override
  String get ustawieniaTytul => pseudo(baza.ustawieniaTytul);

  @override
  String get ustawieniaJezyk => pseudo(baza.ustawieniaJezyk);

  @override
  String get ustawieniaNazwaJezyka => pseudo(baza.ustawieniaNazwaJezyka);

  @override
  String get ustawieniaJakWSystemie => pseudo(baza.ustawieniaJakWSystemie);

  @override
  String get ustawieniaMotyw => pseudo(baza.ustawieniaMotyw);

  @override
  String get ustawieniaMotywJasny => pseudo(baza.ustawieniaMotywJasny);

  @override
  String get ustawieniaMotywCiemny => pseudo(baza.ustawieniaMotywCiemny);

  @override
  String get ustawieniaFormaty => pseudo(baza.ustawieniaFormaty);

  @override
  String get ustawieniaData => pseudo(baza.ustawieniaData);

  @override
  String get ustawieniaGodzina => pseudo(baza.ustawieniaGodzina);

  @override
  String get ustawieniaLiczba => pseudo(baza.ustawieniaLiczba);

  @override
  String get anuluj => pseudo(baza.anuluj);

  @override
  String get zapisz => pseudo(baza.zapisz);

  @override
  String get projektyWylogowacTytul => pseudo(baza.projektyWylogowacTytul);

  @override
  String projektyWylogowacTresc(int n) =>
      pseudo(baza.projektyWylogowacTresc(n));

  @override
  String get szczegolyOtworz => pseudo(baza.szczegolyOtworz);

  @override
  String get szczegolyWybierz => pseudo(baza.szczegolyWybierz);

  @override
  String get szczegolyBrakZadania => pseudo(baza.szczegolyBrakZadania);

  @override
  String get szczegolyZmienTytul => pseudo(baza.szczegolyZmienTytul);

  @override
  String get szczegolyTytul => pseudo(baza.szczegolyTytul);

  @override
  String get szczegolyZrobione => pseudo(baza.szczegolyZrobione);

  @override
  String szczegolyTermin(DateTime data) => pseudo(baza.szczegolyTermin(data));

  @override
  String get szczegolyBezTerminu => pseudo(baza.szczegolyBezTerminu);

  @override
  String get szczegolyUstawTermin => pseudo(baza.szczegolyUstawTermin);

  @override
  String get szczegolyUsunTermin => pseudo(baza.szczegolyUsunTermin);

  @override
  String szczegolyZmieniono(DateTime data) =>
      pseudo(baza.szczegolyZmieniono(data));

  @override
  String get czlonkowieTytul => pseudo(baza.czlonkowieTytul);

  @override
  String czlonkowieTy(String email) => pseudo(baza.czlonkowieTy(email));

  @override
  String get czlonkowieEmail => pseudo(baza.czlonkowieEmail);

  @override
  String get czlonkowieDodaj => pseudo(baza.czlonkowieDodaj);

  @override
  String get czlonkowieUsun => pseudo(baza.czlonkowieUsun);

  @override
  String get czlonkowieBlad => pseudo(baza.czlonkowieBlad);

  @override
  String get czlonkowieBrakKonta => pseudo(baza.czlonkowieBrakKonta);

  @override
  String get czlonkowieOstatniWlasciciel =>
      pseudo(baza.czlonkowieOstatniWlasciciel);

  @override
  String get ustawieniaAkcent => pseudo(baza.ustawieniaAkcent);

  @override
  String ustawieniaKolor(String kolor) => pseudo(baza.ustawieniaKolor(kolor));

  @override
  String get ustawieniaAkcentSkorki => pseudo(baza.ustawieniaAkcentSkorki);

  @override
  String get ustawieniaSkorka => pseudo(baza.ustawieniaSkorka);

  @override
  String ustawieniaNazwaSkorki(String skorka) =>
      pseudo(baza.ustawieniaNazwaSkorki(skorka));

  @override
  String get ustawieniaWiekszeKontrolki =>
      pseudo(baza.ustawieniaWiekszeKontrolki);

  @override
  String get ustawieniaWiekszeKontrolkiOpis =>
      pseudo(baza.ustawieniaWiekszeKontrolkiOpis);

  @override
  String get ustawieniaRozmiarTekstu => pseudo(baza.ustawieniaRozmiarTekstu);

  @override
  String get ustawieniaWysokiKontrast => pseudo(baza.ustawieniaWysokiKontrast);

  @override
  String get ustawieniaWysokiKontrastOpis =>
      pseudo(baza.ustawieniaWysokiKontrastOpis);

  @override
  String get pulpitMenuZadania => pseudo(baza.pulpitMenuZadania);

  @override
  String get pulpitMenuOkno => pseudo(baza.pulpitMenuOkno);

  @override
  String pulpitOProgramie(String nazwa) => pseudo(baza.pulpitOProgramie(nazwa));

  @override
  String pulpitZakoncz(String nazwa) => pseudo(baza.pulpitZakoncz(nazwa));

  @override
  String get pulpitPokaz => pseudo(baza.pulpitPokaz);

  @override
  String pulpitNaDzis(String nazwa, int n) =>
      pseudo(baza.pulpitNaDzis(nazwa, n));

  @override
  String get pulpitUpusc => pseudo(baza.pulpitUpusc);

  @override
  String pulpitDolaczono(int n) => pseudo(baza.pulpitDolaczono(n));

  @override
  String get pulpitNiewyslane => pseudo(baza.pulpitNiewyslane);

  @override
  String get pulpitZlyTyp => pseudo(baza.pulpitZlyTyp);

  @override
  String get pulpitZaDuzy => pseudo(baza.pulpitZaDuzy);

  @override
  String get pulpitZalaczniki => pseudo(baza.pulpitZalaczniki);

  @override
  String pulpitRozmiar(int kb) => pseudo(baza.pulpitRozmiar(kb));

  @override
  String webTytulKarty(String ekran, String aplikacja) =>
      pseudo(baza.webTytulKarty(ekran, aplikacja));

  @override
  String webWProjekcie(String ekran, String projekt) =>
      pseudo(baza.webWProjekcie(ekran, projekt));

  @override
  String get webOpis => pseudo(baza.webOpis);
}
