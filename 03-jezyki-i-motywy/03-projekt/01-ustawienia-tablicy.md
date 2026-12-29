---
id: "3.1"
title: "Projekt: ustawienia tablicy"
difficulty: "advanced"
section: "03-projekt"
prerequisites:
  - "Arabski: pismo od prawej do lewej"
  - "Proces tłumaczenia"
  - "Dostępność wyglądu"
  - "Testy golden"
---

# 3.1 Projekt: ustawienia tablicy

## Informacje o module

- **Poziom trudności:** advanced
- **Wymagania wstępne:** cała ta część, a zwłaszcza [Arabski: pismo od prawej do lewej](../01-jezyki/05-rtl.md), [Proces tłumaczenia](../01-jezyki/07-proces.md), [Tokeny projektowe](../02-motywy/02-tokeny.md), [Dostępność wyglądu](../02-motywy/06-dostepnosc.md) i [Testy golden](../02-motywy/07-golden.md); z części 2 klient tablicy po [module 4.1](../../02-riverpod/04-projekt/01-klient-tablicy.md) i [Ustawienia: język i motyw jako providery](../../02-riverpod/02-aplikacja/07-ustawienia.md). Gdy nie masz klienta z części 2, zacznij od [wersji wzorcowej](../../tablica-wzorzec/README.md).
- **Cele nauki:**
  1. Samodzielnie dodać do istniejącej aplikacji trzeci język, pisany od prawej do lewej, razem z izolacją danych w tłumaczeniach i właściwym językiem zapasowym
  2. Zbudować motyw z parametrami: tokeny statusów, kolor akcentu, skórki, wysoki kontrast i większe kontrolki, wybierane na ekranie ustawień i zapamiętywane
  3. Znaleźć testem błąd kontrastu, którego nie widać w zwykłym motywie, i poprawić go w motywie, a nie na ekranie
  4. Włączyć do projektu kontrolę tekstów z działu 1: spójność plików ARB, pseudolokalizację i tekst 200% na każdym ekranie
  5. Pilnować wyglądu kilku ekranów macierzą goldenów w trzech językach i dwóch jasnościach

---

Klient tablicy z części 2 mówi po polsku i po angielsku, ma jasny i ciemny motyw i pamięta oba wybory. Wszystko inne w wyglądzie jest stałe: jeden kolor, jeden kształt, rozmiar tekstu i kontrast tylko takie, jakie zgłosi system. Na macOS system nie zgłasza ani skali tekstu, ani wysokiego kontrastu ([moduł 2.6](../02-motywy/06-dostepnosc.md)), więc użytkownik nie ma żadnego wyboru. Kolory statusów też są przypadkowe: ikona połączenia na żywo ma kolor tekstu, a zadanie, które jeszcze nie dotarło na serwer, różni się od innych tylko podpisem.

W tym module rozbudujesz ekran ustawień tablicy o rzeczy z całej części: arabski, kolor akcentu, skórki, rozmiar tekstu, wysoki kontrast i większe kontrolki. Do projektu trafią też narzędzia, które tego pilnują: sprawdzanie plików ARB, pseudolokalizacja, test tekstu 200% na każdym ekranie i macierz goldenów. Każda część ma **specyfikację** (co ma działać), **wskazówki** (który moduł się przyda i na co uważać) i **rozwiązanie referencyjne** w rozwijanym bloku, z testami. Spróbuj najpierw bez niego. Gotowy ekran ustawień w ciemnym motywie z turkusowym akcentem wygląda tak:

![Ekran ustawień tablicy w ciemnym motywie, okno 1100 px: sekcja Język z opcjami Jak w systemie, English, العربية i zaznaczonym Polski; przełącznik motywu z wybranym Ciemny; rząd sześciu okrągłych próbek koloru akcentu z zaznaczoną turkusową; sekcja Skórka z wybraną Domyślna; sekcja Rozmiar tekstu z opcjami Jak w systemie, 100%, 150% i 200%. Przełączniki, nagłówki i znaczki wyboru są turkusowe](img/m3_1_ustawienia_pl.png)

## 1. Jak pracować z tym modułem

Punktem wyjścia jest projekt `tablica` w przestrzeni roboczej `taskboard` po module 4.1 części 2 (103 testy). Rozwiązania referencyjne pokazują nowe pliki w całości albo we fragmentach z opisem reszty, a zmienione pliki jako diff. Kolejność sekcji jest kolejnością pracy.

Rozwiązanie **nie przenosi** całego projektu `jezyki_i_motywy`. Bierze z niego pomysły w najprostszej postaci, która wystarcza tablicy:

- **Arabski** — plik `app_ar.arb`, liczba mnoga z sześcioma formami i izolacja kierunku ([1.5](../01-jezyki/05-rtl.md)), język zapasowy ([1.1](../01-jezyki/01-wybor-jezyka.md#3-język-zapasowy)).
- **Tokeny** — dwa kolory statusów w `ThemeExtension`, zharmonizowane z kolorem źródłowym ([2.2](../02-motywy/02-tokeny.md#kolory-bazowe-i-harmonizacja)). Bez wymiarów i bez ekranu statusów.
- **Akcent** — sześć kolorów do wyboru ([2.4](../02-motywy/04-akcent.md)). Bez koloru akcentu systemu i bez własnego koloru z próbnika.
- **Skórki** — trzy skórki zapisane w kodzie. Bez plików JSON w zasobach i bez skórek spod adresu ([2.5](../02-motywy/05-skorki.md)), bo tablica nie potrzebuje skórek spoza aplikacji.
- **Dostępność** — skala tekstu, wysoki kontrast, większe kontrolki i obrys fokusu ([2.6](../02-motywy/06-dostepnosc.md)).
- **Kontrola tekstów** — skrypt spójności ARB i generator pseudolokalizacji skopiowane z [modułu 1.7](../01-jezyki/07-proces.md), testy tekstu 200% z modułu 2.6, goldeny z [modułu 2.7](../02-motywy/07-golden.md).

Nowe i zmienione pliki:

```
tablica/
├── pubspec.yaml, l10n.yaml, .gitignore, dart_test.yaml
├── tool/      spojnosc_arb, generator_pseudo, sprawdz_arb, generuj_pseudo, ci.sh
├── lib/
│   ├── main.dart, l10n/app_ar.arb (nowy), app_pl.arb, app_en.arb
│   ├── wspolne/   rama, tokeny (nowy), skorki (nowy), motyw, pseudo, pseudo_lokalizacje
│   └── ui/        aplikacja, ustawienia/wyglad (nowy), ustawienia, ekran_ustawien
│                  oraz ekrany z danymi w tekstach i kolorami statusów
└── test/
    ├── fonty/     Roboto i Noto Sans Arabic z licencjami
    ├── golden/    pomocnik pokaz(), goldeny
    └── wyglad/    wygląd, teksty, pseudolokalizacja, ćwiczenia
```

Gotowy serwer leży w katalogu `serwer/` tego repozytorium (jak go uruchomić, opisuje `serwer/README.md`), więc nie trzeba go pisać. Aplikację uruchamiasz tak samo jak w części 2: najpierw serwer do ćwiczeń z [modułu 2.7 Riverpoda](../../02-riverpod/02-aplikacja/07-ustawienia.md#6-uruchomienie-z-serwerem), potem klient. Zrzuty w tym module pochodzą z wersji webowej połączonej z tym serwerem. Ala ma w nim projekty „Dom” i „Praca”.

> **Jak czytać kod.** W diffach linia z `-` znika, a linia z `+` dochodzi. Linie bez znaku to kontekst, a ` …` oznacza pominięty fragment pliku.

## 2. Arabski i dane w tekstach

### Specyfikacja

- Aplikacja ma trzeci język, arabski, ze wszystkimi tekstami. Wybór „Jak w systemie” na komputerze po arabsku daje arabski interfejs od prawej do lewej.
- Gdy język systemu nie jest żadnym z trzech, aplikacja mówi po angielsku.
- Dane wstawiane do zdań (adres e-mail, adres serwera, adres strony) zostają w całości od lewej do prawej także w zdaniu arabskim.
- Każdy klucz w szablonie ma opis dla tłumacza, a generator pilnuje tego sam.

### Wskazówki

- Plik `app_ar.arb` budujesz jak w [module 1.5](../01-jezyki/05-rtl.md). Liczba mnoga `zadaniaOczekujace` potrzebuje sześciu form: `zero`, `one`, `two`, `few`, `many` i `other`.
- Język zapasowy to pierwszy z `supportedLocales` ([moduł 1.1](../01-jezyki/01-wybor-jezyka.md#3-język-zapasowy)), a `gen-l10n` układa języki alfabetycznie. Zmienia to opcja `preferred-supported-locales`.
- `required-resource-attributes` z [modułu 1.7](../01-jezyki/07-proces.md#wymagane-metadane-required-resource-attributes) zamienia brak opisu w błąd generatora.
- Izolację kierunku opisuje [moduł 1.5](../01-jezyki/05-rtl.md#izolacja-kierunku). Wstawiasz ją w kodzie przy wywołaniu tłumaczenia, nie w ARB: tłumacz nie musi o niej pamiętać.

> **Pułapka:** bez `preferred-supported-locales` lista `supportedLocales` to `[ar, en, pl]`. Użytkownik z niemieckim systemem dostałby wtedy arabski, czyli interfejs od prawej do lewej w języku, którego prawie na pewno nie zna. Wynik `basicLocaleListResolution` dla `[de]` i takiej listy to `ar`. Test z sekcji 7 sprawdza obie listy.

> **Pułapka:** izolacja zmienia tekst na ekranie, więc stare testy, które szukają zdania z adresem, przestają działać. W tablicy przestaje przechodzić 8 testów, wszystkie z tym samym komunikatem:
>
> ```
> Expected: exactly one matching candidate
>   Actual: _TextWidgetFinder:<Found 0 widgets with text "Zalogowano jako ala@example.com": []>
>    Which: means none were found but one was expected
> ```
>
> Na ekranie tekst wygląda identycznie, bo znaki FSI i PDI nie mają kształtu. W testach trzeba dopisać je jawnie: `'Zalogowano jako \u2068ala@example.com\u2069'`. Nie wklejaj ich jako niewidocznych znaków: w kodzie zostaną, ale nikt ich nie zobaczy przy przeglądzie zmian.

<details><summary>Rozwiązanie referencyjne: arabski i dane w tekstach</summary>

W `l10n.yaml` dochodzą dwie opcje. Szablon `app_pl.arb` ma już opisy wszystkich kluczy z części 2, więc druga opcja niczego nie psuje, a od teraz pilnuje nowych kluczy.

```diff
 template-arb-file: app_pl.arb
 output-localization-file: app_localizations.dart
 nullable-getter: false
+preferred-supported-locales: [en]
+required-resource-attributes: true
```

Funkcja `izoluj` trafia do `lib/wspolne/rama.dart`, obok skrótu `context.l10n`:

```diff
       _ => ThemeMode.system,
     };
 
+/// Otacza dane wstawiane do tłumaczeń (adresy e-mail, adresy stron)
+/// znakami izolacji kierunku FSI i PDI (moduł 1.5): w zdaniu arabskim
+/// adres zostaje w całości od lewej do prawej, a jego kropki i nawiasy
+/// nie mieszają się ze zdaniem wokół.
+String izoluj(String tekst) => '\u2068$tekst\u2069';
+
 /// Skrót: context.l10n zamiast AppLocalizations.of(context).
 extension Tlumaczenia on BuildContext {
   AppLocalizations get l10n => AppLocalizations.of(this);
```

Dane w tłumaczeniach są w czterech miejscach: adres e-mail na liście projektów i na liście członków, adres serwera i adres nieznanej strony. Wszystkie zmienia się tak samo, na przykład w `lib/ui/projekty/ekran_projektow.dart`:

```diff
           constraints: const BoxConstraints(maxWidth: 600),
           child: Column(
             children: [
-              ListTile(title: Text(context.l10n.projektyZalogowanoJako(email))),
+              ListTile(
+                title: Text(context.l10n.projektyZalogowanoJako(izoluj(email))),
+              ),
               if (projekty.isLoading && projekty.hasValue)
                 const LinearProgressIndicator(),
               Expanded(
```

W `lib/ui/czlonkowie/ekran_czlonkow.dart` to `czlonkowieTy(izoluj(czlonek.email))`, w `lib/ui/serwer/ekran_serwera.dart` `serwerAdres(izoluj('$adres'))`, a w `lib/ui/nawigacja/ekrany.dart` `nawigacjaNieZnalezionoTresc(izoluj('$adres'))`. Adres e-mail w kolumnie członków bez tłumaczenia (`: czlonek.email`) zostaje bez izolacji: stoi sam, a nie w zdaniu.

Testy szukające tych zdań dostają znaki izolacji, na przykład w `test/ui/sesja_test.dart`:

```dart nocheck
    expect(
      find.text('Zalogowano jako \u2068ala@example.com\u2069'),
      findsOneWidget,
    );
```

Tak samo zmieniają się `test/ui/sesja_test.dart` w dwóch innych miejscach, `test/ui/aplikacja_test.dart`, `test/ui/cwiczenia_test.dart`, `test/ui/ekran_serwera_test.dart` (`'Adres: \u2068http://localhost:8080\u2069'`), `test/ui/projekt_koncowy_test.dart` i `test/widgety/ekran_projektow_test.dart`.

Plik arabski zawiera już teksty ekranu ustawień z sekcji 5. Liczba mnoga `zadaniaOczekujace` ma formę `zero`, a nie `=0`: ćwiczenie 2 pokazuje, dlaczego.

<details><summary>Pełny plik: <code>lib/l10n/app_ar.arb</code> (96 linii)</summary>

```json
{
  "@@locale": "ar",
  "tytulAplikacji": "لوحة المهام",
  "serwerTytul": "الخادم",
  "serwerAdres": "العنوان: {adres}",
  "serwerPolaczono": "تم الاتصال بالخادم",
  "serwerWersjaApi": "إصدار الواجهة البرمجية: {wersja}",
  "serwerCzas": "وقت الخادم: {czas}",
  "serwerBrakPolaczenia": "تعذّر الاتصال بالخادم",
  "serwerBladOdpowiedzi": "ردّ الخادم بالخطأ {status}",
  "serwerSprawdzPonownie": "تحقّق مرة أخرى",
  "odswiez": "تحديث",
  "sprobujPonownie": "حاول مرة أخرى",
  "bladSesjaWygasla": "انتهت الجلسة. سجّل الدخول مرة أخرى.",
  "logowanieTytul": "تسجيل الدخول",
  "logowanieEmail": "البريد الإلكتروني",
  "logowanieHaslo": "كلمة المرور",
  "logowanieZaloguj": "دخول",
  "logowanieZleDane": "البريد الإلكتروني أو كلمة المرور غير صحيحة",
  "projektyTytul": "المشاريع",
  "projektyWyloguj": "تسجيل الخروج",
  "projektyZalogowanoJako": "تم تسجيل الدخول باسم {email}",
  "projektyPusto": "ليس لديك أي مشروع بعد",
  "projektyRola": "{rola, select, owner{مالك} editor{محرّر} viewer{قراءة فقط} other{{rola}}}",
  "projektyBlad": "تعذّر تحميل المشاريع",
  "zadaniaNowe": "مهمة جديدة",
  "zadaniaDodaj": "إضافة",
  "zadaniaUsun": "حذف",
  "zadaniaPusto": "لا توجد مهام في هذا المشروع",
  "zadaniaBlad": "تعذّر تحميل المهام",
  "zadaniaBrakProjektu": "هذا المشروع غير موجود أو ليست لديك صلاحية الوصول إليه",
  "nawigacjaNieZnalezionoTytul": "الصفحة غير موجودة",
  "nawigacjaNieZnalezionoTresc": "العنوان {adres} لا يؤدي إلى أي شاشة.",
  "nawigacjaDoProjektow": "الانتقال إلى المشاريع",
  "bladNiepoprawneDane": "رفض الخادم البيانات المُدخلة",
  "bladZaStaraWersja": "هذا الإصدار من التطبيق لم يعد مدعومًا",
  "bladBrakUprawnien": "ليست لديك صلاحية لهذه العملية",
  "bladNieZnaleziono": "لم يعد هذا موجودًا على الخادم",
  "bladZaDuzoZapytan": "محاولات كثيرة جدًا. انتظر قليلًا ثم حاول مرة أخرى.",
  "bladSerwera": "يواجه الخادم مشكلة. حاول مرة أخرى لاحقًا.",
  "zadaniaTytulNiepoprawny": "يجب ألا يكون العنوان فارغًا، والحد الأقصى لطوله {max}",
  "aktualizacjaTytul": "يلزم إصدار أحدث",
  "aktualizacjaTresc": "لم يعد الخادم يدعم هذا الإصدار من التطبيق. ثبّت إصدارًا أحدث لمواصلة العمل.",
  "aktualizacjaTwojaWersja": "إصدارك: {wersja}",
  "aktualizacjaWymaganaWersja": "الحد الأدنى المطلوب: {wersja}",
  "zadaniaSynchronizuj": "مزامنة",
  "zadaniaNiewyslane": "بانتظار الإرسال",
  "zadaniaOczekujace": "{n, plural, zero{كل التغييرات على الخادم} one{تغيير واحد بانتظار الإرسال} two{تغييران بانتظار الإرسال} few{{n} تغييرات بانتظار الإرسال} many{{n} تغييرًا بانتظار الإرسال} other{{n} تغيير بانتظار الإرسال}}",
  "zadaniaKonflikty": "غيّر شخص آخر المهام نفسها أو رفض الخادم التغيير. راجع القائمة.",
  "zadaniaNaZywo": "تظهر تغييرات الآخرين فورًا",
  "zadaniaBezPolaczenia": "لا يوجد اتصال مباشر. جارٍ إعادة الاتصال…",
  "ustawieniaTytul": "الإعدادات",
  "ustawieniaJezyk": "اللغة",
  "ustawieniaNazwaJezyka": "العربية",
  "ustawieniaJakWSystemie": "مثل النظام",
  "ustawieniaMotyw": "السمة",
  "ustawieniaMotywJasny": "فاتحة",
  "ustawieniaMotywCiemny": "داكنة",
  "ustawieniaFormaty": "التواريخ والأرقام",
  "ustawieniaData": "التاريخ",
  "ustawieniaGodzina": "الساعة",
  "ustawieniaLiczba": "العدد",
  "anuluj": "إلغاء",
  "zapisz": "حفظ",
  "projektyWylogowacTytul": "تسجيل الخروج؟",
  "projektyWylogowacTresc": "{n, plural, zero{لا توجد تغييرات بانتظار الإرسال.} one{تغيير واحد لم يصل إلى الخادم. سيضيع بعد تسجيل الخروج.} two{تغييران لم يصلا إلى الخادم. سيضيعان بعد تسجيل الخروج.} few{{n} تغييرات لم تصل إلى الخادم. ستضيع بعد تسجيل الخروج.} many{{n} تغييرًا لم تصل إلى الخادم. ستضيع بعد تسجيل الخروج.} other{{n} تغيير لم تصل إلى الخادم. ستضيع بعد تسجيل الخروج.}}",
  "szczegolyOtworz": "التفاصيل",
  "szczegolyWybierz": "اختر مهمة من القائمة",
  "szczegolyBrakZadania": "هذه المهمة غير موجودة في المشروع",
  "szczegolyZmienTytul": "تعديل العنوان",
  "szczegolyTytul": "العنوان",
  "szczegolyZrobione": "منجزة",
  "szczegolyTermin": "الموعد النهائي: {data}",
  "szczegolyBezTerminu": "بلا موعد نهائي",
  "szczegolyUstawTermin": "تحديد الموعد النهائي",
  "szczegolyUsunTermin": "إزالة الموعد النهائي",
  "szczegolyZmieniono": "آخر تغيير على الخادم: {data}",
  "czlonkowieTytul": "الأعضاء",
  "czlonkowieTy": "{email} (أنت)",
  "czlonkowieEmail": "البريد الإلكتروني للعضو",
  "czlonkowieDodaj": "إضافة",
  "czlonkowieUsun": "إزالة من المشروع",
  "czlonkowieBlad": "تعذّر تحميل الأعضاء",
  "czlonkowieBrakKonta": "لا يوجد حساب بهذا العنوان",
  "czlonkowieOstatniWlasciciel": "يجب أن يكون للمشروع مالك واحد على الأقل",
  "ustawieniaAkcent": "لون التمييز",
  "ustawieniaKolor": "{kolor, select, niebieski{أزرق} turkusowy{فيروزي} zielony{أخضر} pomaranczowy{برتقالي} czerwony{أحمر} fioletowy{بنفسجي} other{{kolor}}}",
  "ustawieniaAkcentSkorki": "لهذا النمط ألوانه الخاصة.",
  "ustawieniaSkorka": "النمط",
  "ustawieniaNazwaSkorki": "{skorka, select, domyslna{الافتراضي} ostra{زوايا حادة} marka{الوادي الأخضر (علامة العميل)} other{{skorka}}}",
  "ustawieniaWiekszeKontrolki": "عناصر تحكم أكبر",
  "ustawieniaWiekszeKontrolkiOpis": "أزرار وحقول أعلى، وأهداف نقر لا تقل عن 48 بكسل. أنسب للشاشات اللمسية.",
  "ustawieniaRozmiarTekstu": "حجم النص",
  "ustawieniaWysokiKontrast": "تباين عالٍ",
  "ustawieniaWysokiKontrastOpis": "نص أغمق وحواف أوضح. يُفعَّل أيضًا عندما يطلب النظام تباينًا عاليًا."
}
```

</details>

</details>

## 3. Motyw z parametrami

### Specyfikacja

- Ikona kanału na żywo na pasku zadań ma kolor sukcesu, gdy aplikacja jest połączona, i kolor ostrzeżenia, gdy połączenia nie ma. Podpis „Czeka na wysłanie” przy zadaniu ma kolor ostrzeżenia. Ikona połączenia na ekranie serwera ma kolor sukcesu.
- Kolory statusów pasują do palety: zmieniają się z akcentem, jasnością i kontrastem, a na tle listy i wybranego wiersza mają kontrast co najmniej 4,5:1.
- Do wyboru jest sześć kolorów akcentu i trzy skórki: domyślna, „ostre narożniki” (promień 2) oraz skórka marki klienta z własnym zielonym kolorem i promieniem 8. Skórka marki ignoruje akcent.
- Motyw ma wersję wysokiego kontrastu i wersję z większymi kontrolkami: cele kliknięcia co najmniej 48 pikseli także na desktopie.
- Przycisk z fokusem klawiatury ma wyraźny obrys.

### Wskazówki

- `KoloryStatusow` to uproszczona wersja z [modułu 2.2](../02-motywy/02-tokeny.md#kolory-bazowe-i-harmonizacja): dwa statusy, każdy z kolorem i kolorem treści na nim. `Blend.harmonize` pochodzi z pakietu `material_color_utilities`, który trzeba dodać do zależności.
- Funkcja `motyw()` dostaje parametry jak w [module 2.4](../02-motywy/04-akcent.md#motyw-z-parametrami): kolor źródłowy, wariant palety, kontrast, promień i gęstość. Wariant `fidelity` zachowuje kolor marki rozpoznawalnym ([moduł 2.5](../02-motywy/05-skorki.md)).
- Większe kontrolki to `VisualDensity.standard` i `MaterialTapTargetSize.padded` ([moduł 2.6](../02-motywy/06-dostepnosc.md#rozmiar-celu-zależy-od-platformy-i-gęstości)), a obrys fokusu to `side` w stylu przycisków ([moduł 2.6](../02-motywy/06-dostepnosc.md#fokus-którego-nie-widać)).

> **Pułapka:** w części 2 wybrany wiersz listy zadań ma tło `secondaryContainer`. W zwykłym motywie to dobry wybór. Przy `contrastLevel: 1` kontenery odwracają jednak jasność: w jasnym motywie `secondaryContainer` staje się ciemny, w ciemnym jasny. `CheckboxListTile` pisze tekst wybranego wiersza kolorem `secondary`, który leży po tej samej stronie skali. Test kontrastu z sekcji 6 zgłasza w wariantach `(light, true)` i `(dark, true)`:
>
> ```
> Expected contrast ratio of at least 4.5 but found 1.55 for a font size of 16.0.
> ```
>
> Poprawka przez `ListTileThemeData(selectedColor: …)` nic nie zmienia: `CheckboxListTile` przekazuje do wiersza własny `selectedColor` (`activeColor`, potem `checkboxTheme.fillColor`, a na końcu `colorScheme.secondary`) i ten wygrywa z motywem listy. Działa zmiana tła: `surfaceContainerHighest` należy do rodziny powierzchni i nie odwraca jasności, więc `secondary` ma na nim kontrast około 8:1 w obu motywach wysokiego kontrastu. Tło ustawia motyw, a nie ekran, więc jedna zmiana obejmuje każdą listę z wyborem.

<details><summary>Rozwiązanie referencyjne: motyw z parametrami</summary>

Najpierw zależność:

```diff
   go_router: ^18.2.0
   http: ^1.7.0
   intl: ^0.20.3
+  material_color_utilities: ^0.13.0
   material_ui: ^1.1.0
   path_provider: ^2.1.6
   riverpod_annotation: ^4.0.8
```

Tokeny statusów są w nowym pliku `lib/wspolne/tokeny.dart`. Każdy status ma własną paletę tonalną z koloru bazowego przesuniętego w stronę koloru źródłowego, więc z każdym akcentem dostaje inny odcień, a z kontrastem i jasnością inny ton. `naKolorze` przyda się, gdy na kolorze statusu pojawi się tekst, na przykład w plakietce.

```dart nocheck
import 'package:material_color_utilities/material_color_utilities.dart';
import 'package:material_ui/material_ui.dart';

/// Kolor statusu z treścią na nim, na wzór primary i onPrimary.
typedef KolorStatusu = ({Color kolor, Color naKolorze});

/// Kolory bazowe statusów, zanim dopasuje się je do palety aplikacji.
const bazaSukcesu = Color(0xFF2E7D32);
const bazaOstrzezenia = Color(0xFFFFB300);

/// Status z własnej palety tonalnej: odcień bazy przesunięty w stronę
/// koloru źródłowego (Blend.harmonize), ton i kontrast jak w palecie.
KolorStatusu kolorStatusu(
  Color baza,
  Color zrodlo,
  Brightness jasnosc,
  double kontrast,
) {
  final paleta = ColorScheme.fromSeed(
    seedColor: Color(Blend.harmonize(baza.toARGB32(), zrodlo.toARGB32())),
    brightness: jasnosc,
    contrastLevel: kontrast,
  );
  return (kolor: paleta.primary, naKolorze: paleta.onPrimary);
}

/// Kolory semantyczne, których nie ma w ColorScheme: zmiany na serwerze
/// (sukces) i zmiany, które jeszcze tam nie dotarły (ostrzeżenie).
class KoloryStatusow extends ThemeExtension<KoloryStatusow> {
  const KoloryStatusow({required this.sukces, required this.ostrzezenie});

  factory KoloryStatusow.dla(
    Color zrodlo,
    Brightness jasnosc,
    double kontrast,
  ) => KoloryStatusow(
    sukces: kolorStatusu(bazaSukcesu, zrodlo, jasnosc, kontrast),
    ostrzezenie: kolorStatusu(bazaOstrzezenia, zrodlo, jasnosc, kontrast),
  );

  final KolorStatusu sukces;
  final KolorStatusu ostrzezenie;
```

Reszta klasy to metody jak w [module 2.2](../02-motywy/02-tokeny.md#kolorystatusow). `ThemeExtension` wymaga dwóch: `copyWith` i `lerp`, który przez `Color.lerp` przechodzi płynnie między oboma kolorami każdego statusu (bez niego zmiana motywu przeskoczyłaby w statusach od razu). Do tego dochodzą `==` i `hashCode`. Pod klasą stoi skrót `context.statusy`, czyli `Theme.of(this).extension<KoloryStatusow>()!` w rozszerzeniu `TokenyMotywu` na `BuildContext`.

Akcenty i skórki to stałe. Klucze akcentów i identyfikatory skórek są zarazem wartościami `select` w ARB (sekcja 5) i wartościami w zapisie ustawień (sekcja 4), dlatego są to polskie słowa bez znaków diakrytycznych.

```dart
// plik: lib/wspolne/skorki.dart
import 'package:material_ui/material_ui.dart';

import 'motyw.dart';

/// Kolory akcentu do wyboru. Klucze to wartości `select` w ARB
/// (ustawieniaKolor) i wartości zapisane w preferencjach.
const akcenty = <String, Color>{
  'niebieski': kolorZrodlowy,
  'turkusowy': Color(0xFF00897B),
  'zielony': Color(0xFF43A047),
  'pomaranczowy': Color(0xFFF57C00),
  'czerwony': Color(0xFFD32F2F),
  'fioletowy': Color(0xFF7E57C2),
};

/// Skórka: paleta marki albo akcent użytkownika i kształt elementów.
class Skorka {
  const Skorka({required this.id, this.marka, this.promien});

  /// Identyfikator: wartość `select` w ARB (ustawieniaNazwaSkorki).
  final String id;

  /// Stały kolor źródłowy marki; null: kolor akcentu użytkownika.
  final Color? marka;

  /// Promień zaokrągleń kart, przycisków i dialogów; null: kształty
  /// domyślne Material 3.
  final double? promien;
}

/// Skórki aplikacji, w kolejności na ekranie ustawień. Pierwsza jest
/// domyślna.
const skorki = [
  Skorka(id: 'domyslna'),
  Skorka(id: 'ostra', promien: 2),
  Skorka(id: 'marka', marka: Color(0xFF2E7D32), promien: 8),
];

/// Skórka o identyfikatorze [id]; nieznany (np. z innej wersji
/// aplikacji) daje domyślną.
Skorka skorka(String id) =>
    skorki.firstWhere((s) => s.id == id, orElse: () => skorki.first);
```

`motyw()` dostaje parametry z wartościami domyślnymi, więc wywołanie bez nich daje dawny motyw tablicy. Kształt skórki trafia do kart, dialogów i wszystkich przycisków, a styl przycisków dostaje obrys fokusu. Plik zmienia się prawie w całości, więc tu jest po zmianach:

<details><summary>Pełny plik po zmianach: <code>lib/wspolne/motyw.dart</code> (68 linii)</summary>

```dart
// plik: lib/wspolne/motyw.dart
import 'package:material_ui/material_ui.dart';

import 'tokeny.dart';

/// Kolor źródłowy: Material 3 wylicza z niego całą paletę barw.
const kolorZrodlowy = Color(0xFF3F6FB5);

/// Motyw z koloru źródłowego. Bez parametrów nazwanych: kolor projektu,
/// zwykły kontrast, kształty i gęstość domyślne.
ThemeData motyw(
  Brightness jasnosc, {
  Color zrodlo = kolorZrodlowy,
  DynamicSchemeVariant wariant = DynamicSchemeVariant.tonalSpot,
  double kontrast = 0,
  double? promien,
  bool wiekszeKontrolki = false,
}) {
  final schemat = ColorScheme.fromSeed(
    seedColor: zrodlo,
    brightness: jasnosc,
    dynamicSchemeVariant: wariant,
    contrastLevel: kontrast,
  );
  final ksztalt = promien == null
      ? null
      : RoundedRectangleBorder(borderRadius: BorderRadius.circular(promien));
  final ksztaltPrzycisku = ksztalt == null
      ? null
      : WidgetStatePropertyAll(ksztalt);
  // Fokus z klawiatury: obrys 2 px na zewnątrz przycisku (moduł 2.6),
  // razem z kształtem skórki. Poza fokusem ramka domyślna.
  final przycisk = ButtonStyle(
    shape: ksztaltPrzycisku,
    side: WidgetStateProperty.resolveWith(
      (stany) => stany.contains(WidgetState.focused)
          ? BorderSide(
              color: schemat.onSurface,
              width: 2,
              strokeAlign: BorderSide.strokeAlignOutside,
            )
          : null,
    ),
  );
  return ThemeData(
    colorScheme: schemat,
    // null: gęstość i cele kliknięcia domyślne dla platformy (na
    // desktopie kompaktowe), inaczej jak na ekranie dotykowym.
    visualDensity: wiekszeKontrolki ? VisualDensity.standard : null,
    materialTapTargetSize: wiekszeKontrolki
        ? MaterialTapTargetSize.padded
        : null,
    // Tło wybranego wiersza z rodziny powierzchni: przy wysokim kontraście
    // kontenery ciemnieją, a CheckboxListTile pisze w nim kolorem secondary.
    listTileTheme: ListTileThemeData(
      selectedTileColor: schemat.surfaceContainerHighest,
    ),
    cardTheme: CardThemeData(shape: ksztalt),
    dialogTheme: DialogThemeData(shape: ksztalt),
    filledButtonTheme: FilledButtonThemeData(style: przycisk),
    outlinedButtonTheme: OutlinedButtonThemeData(style: przycisk),
    textButtonTheme: TextButtonThemeData(style: przycisk),
    iconButtonTheme: IconButtonThemeData(style: przycisk),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: ButtonStyle(shape: ksztaltPrzycisku),
    ),
    extensions: [KoloryStatusow.dla(zrodlo, jasnosc, kontrast)],
  );
}
```

</details>

Ekran zadań (`lib/ui/zadania/ekran_zadan.dart`, z importem `tokeny.dart`) bierze kolory ze statusów. Ikona kanału dostaje trzeci element rekordu, kolor, i rysuje się jako `Icon(ikona, color: kolor)`:

```dart nocheck
    final statusy = context.statusy;
    final (ikona, opis, kolor) = switch (ref.watch(
      kanalProjektuProvider(projektId),
    )) {
      AsyncData(value: StanKanalu.polaczony) => (
        Icons.cloud_done_outlined,
        context.l10n.zadaniaNaZywo,
        statusy.sukces.kolor,
      ),
      // Sesja albo wersja aplikacji się skończyła: zajmie się tym router.
      AsyncData(value: StanKanalu.zakonczony) => (null, null, null),
      // Łączenie, ponowna próba po zerwaniu albo błąd.
      _ => (
        Icons.cloud_off_outlined,
        context.l10n.zadaniaBezPolaczenia,
        statusy.ostrzezenie.kolor,
      ),
    };
```

W wierszu zadania podpis dostaje kolor ostrzeżenia, a dawne `selectedTileColor: Theme.of(context).colorScheme.secondaryContainer` znika, bo tło wybranego wiersza daje teraz motyw:

```dart nocheck
      subtitle: niewyslane
          ? Text(
              context.l10n.zadaniaNiewyslane,
              style: TextStyle(color: context.statusy.ostrzezenie.kolor),
            )
          : null,
      // Tło wybranego wiersza daje listTileTheme w motywie.
      selected: wybrane,
```

Ekran serwera (`lib/ui/serwer/ekran_serwera.dart`, też z importem `tokeny.dart`) rysuje ikonę połączenia jako `Icon(Icons.cloud_done, size: 48, color: context.statusy.sukces.kolor)` zamiast w kolorze `primary`.

</details>

## 4. Wybór wyglądu: model, provider i `MediaQuery`

### Specyfikacja

- Akcent, skórka, skala tekstu (jak w systemie, 100%, 150% albo 200%), wysoki kontrast i większe kontrolki są zapisywane i przetrwają ponowne uruchomienie. Aplikacja nie miga przy starcie domyślnym wyglądem.
- Zapis z innej wersji aplikacji (nieznany akcent, skórka albo skala) nie psuje reszty: nieznane pole dostaje wartość domyślną.
- Skala wybrana w aplikacji zastępuje systemową; „jak w systemie” zostawia systemową.
- Wysoki kontrast działa, gdy włączy go użytkownik **albo** system.

### Wskazówki

- Pięć pól wyglądu zapisuj razem, jako jeden JSON pod jednym kluczem. Każdy wybór na ekranie zmienia wtedy jeden zapis, a model można sprawdzić bez Fluttera.
- Provider ustawień buduj jak `TrybMotywu` z [modułu 2.7 Riverpoda](../../02-riverpod/02-aplikacja/07-ustawienia.md): `AsyncNotifier` z odczytem w `build` i zapisem po zmianie stanu. Wczytaj go w `main()` razem z językiem i trybem ([moduł 2.7 Riverpoda, sekcja 4](../../02-riverpod/02-aplikacja/07-ustawienia.md#4-bez-mignięcia-przy-starcie)).
- Cztery motywy (jasny, ciemny i ich wersje wysokiego kontrastu) liczy jeden provider, jak w [module 2.4](../02-motywy/04-akcent.md#motywy-w-providerze-rama-z-providera).
- Skalę i kontrast z ustawień dokłada `MediaQuery` **nad** `MaterialApp` ([moduł 2.6](../02-motywy/06-dostepnosc.md#własny-przełącznik-nad-materialapp)): `MaterialApp` wybiera motyw wysokiego kontrastu z `MediaQuery`, które widzi nad sobą.

<details><summary>Rozwiązanie referencyjne: wybór wyglądu</summary>

Model jest w nowym pliku `lib/ui/ustawienia/wyglad.dart`. Odczyt sprawdza każde pole osobno: lokalna funkcja `pole` przepuszcza wartość, która ma właściwy typ i przechodzi sprawdzenie, a w każdym innym przypadku zwraca wartość domyślną. Skala ma osobliwość: `jsonDecode` czyta `2` jako `int`, a `2.0` jako `double`, więc pole ma typ `num?` i trafia do modelu przez `toDouble()`.

```dart nocheck
import 'dart:convert';

import 'package:material_ui/material_ui.dart';

import '../../wspolne/skorki.dart';

/// Skale tekstu do wyboru; null to „jak w systemie”.
const skaleTekstu = [null, 1.0, 1.5, 2.0];

/// Wartość „bez zmiany” w [Wyglad.copyWith] dla pola, które może być null.
const _bezZmiany = Object();

/// Wygląd wybrany w ustawieniach: akcent, skórka i dostępność.
@immutable
class Wyglad {
  const Wyglad({
    this.akcent = 'niebieski',
    this.skorka = 'domyslna',
    this.skalaTekstu,
    this.wysokiKontrast = false,
    this.wiekszeKontrolki = false,
  });

  /// Odczyt zapisu. Pole, którego ta wersja aplikacji nie zna albo nie
  /// rozumie, dostaje wartość domyślną; reszta zostaje.
  factory Wyglad.zJson(String tekst) {
    const d = Wyglad();
    final Map<String, Object?> json;
    try {
      final odczyt = jsonDecode(tekst);
      if (odczyt is! Map<String, Object?>) return d;
      json = odczyt;
    } on FormatException {
      return d;
    }
    T pole<T>(String nazwa, T domyslna, bool Function(T) poprawna) =>
        switch (json[nazwa]) {
          final T wartosc when poprawna(wartosc) => wartosc,
          _ => domyslna,
        };
    return Wyglad(
      akcent: pole('akcent', d.akcent, akcenty.containsKey),
      skorka: pole('skorka', d.skorka, (id) => skorki.any((s) => s.id == id)),
      // JSON nie odróżnia 1 od 1.0: jsonDecode daje int albo double.
      skalaTekstu: pole<num?>(
        'skalaTekstu',
        null,
        (s) => skaleTekstu.contains(s?.toDouble()),
      )?.toDouble(),
      wysokiKontrast: pole('wysokiKontrast', false, (_) => true),
      wiekszeKontrolki: pole('wiekszeKontrolki', false, (_) => true),
    );
  }
```

Dalej są pola z konstruktora (`akcent`, `skorka`, `double? skalaTekstu`, `wysokiKontrast`, `wiekszeKontrolki`), `doJson()` z `jsonEncode` mapy tych pięciu pól oraz `==` i `hashCode`. `null` w skali jest prawdziwym wyborem („jak w systemie”), dlatego `copyWith` odróżnia „nie zmieniaj” od „ustaw null” stałą `_bezZmiany`:

```dart nocheck
  /// Kopia ze zmienionymi polami. skalaTekstu przyjmuje też null
  /// („jak w systemie”), dlatego brak argumentu to osobna wartość.
  Wyglad copyWith({
    String? akcent,
    String? skorka,
    Object? skalaTekstu = _bezZmiany,
    bool? wysokiKontrast,
    bool? wiekszeKontrolki,
  }) => Wyglad(
    akcent: akcent ?? this.akcent,
    skorka: skorka ?? this.skorka,
    skalaTekstu: identical(skalaTekstu, _bezZmiany)
        ? this.skalaTekstu
        : skalaTekstu as double?,
    wysokiKontrast: wysokiKontrast ?? this.wysokiKontrast,
    wiekszeKontrolki: wiekszeKontrolki ?? this.wiekszeKontrolki,
  );
```

Na końcu pliku, poza klasą, jest `zUstawieniami`: dane systemu z wyborem użytkownika.

```dart nocheck
/// Dane z systemu uzupełnione o wybór w aplikacji (moduł 2.6): wybrana
/// skala zastępuje systemową, a wysoki kontrast z systemu zostaje.
MediaQueryData zUstawieniami(MediaQueryData system, Wyglad wyglad) =>
    system.copyWith(
      textScaler: switch (wyglad.skalaTekstu) {
        null => system.textScaler,
        final skala => TextScaler.linear(skala),
      },
      highContrast: system.highContrast || wyglad.wysokiKontrast,
    );
```

Provider zapisu i provider motywów trafiają do `lib/ui/ustawienia/ustawienia.dart`. `zmien` przyjmuje funkcję, więc ekran zmienia jedno pole, a reszta zostaje. Typ `Motywy` to rekord z czterema motywami. Skórka marki daje kolor źródłowy i wariant `fidelity`; pozostałe skórki biorą akcent.

```diff
 import 'package:riverpod_annotation/riverpod_annotation.dart';
 
 import '../../dane/preferencje.dart';
+import '../../wspolne/motyw.dart';
 import '../../wspolne/rama.dart';
+import '../../wspolne/skorki.dart';
+import 'wyglad.dart';
 
 part 'ustawienia.g.dart';
 
 …
   }
 }
 
+/// Akcent, skórka i dostępność, zapisane razem jako jeden JSON.
+@Riverpod(keepAlive: true)
+class UstawieniaWygladu extends _$UstawieniaWygladu {
+  static const klucz = 'ustawienia.wyglad';
+
+  @override
+  Future<Wyglad> build() async {
+    final zapisany = await ref.watch(preferencjeProvider).getString(klucz);
+    return zapisany == null ? const Wyglad() : Wyglad.zJson(zapisany);
+  }
+
+  /// Zmienia wygląd, np. `zmien((w) => w.copyWith(akcent: 'zielony'))`.
+  Future<void> zmien(Wyglad Function(Wyglad) zmiana) async {
+    await _poWczytaniu(future);
+    final nowy = zmiana(state.value ?? const Wyglad());
+    state = AsyncData(nowy);
+    await ref.read(preferencjeProvider).setString(klucz, nowy.doJson());
+  }
+}
+
+/// Motywy zwykłe i motywy wysokiego kontrastu.
+typedef Motywy = ({
+  ThemeData jasny,
+  ThemeData ciemny,
+  ThemeData kontrastowyJasny,
+  ThemeData kontrastowyCiemny,
+});
+
+/// Motywy z wybranego wyglądu. Skórka marki ma własny kolor i wariant
+/// fidelity (kolor marki rozpoznawalny), pozostałe biorą akcent.
+@riverpod
+Motywy motywy(Ref ref) {
+  final wyglad = ref.watch(ustawieniaWygladuProvider).value ?? const Wyglad();
+  final wybrana = skorka(wyglad.skorka);
+  ThemeData dla(Brightness jasnosc, double kontrast) => motyw(
+    jasnosc,
+    zrodlo: wybrana.marka ?? akcenty[wyglad.akcent] ?? kolorZrodlowy,
+    wariant: wybrana.marka == null
+        ? DynamicSchemeVariant.tonalSpot
+        : DynamicSchemeVariant.fidelity,
+    kontrast: kontrast,
+    promien: wybrana.promien,
+    wiekszeKontrolki: wyglad.wiekszeKontrolki,
+  );
+  return (
+    jasny: dla(Brightness.light, 0),
+    ciemny: dla(Brightness.dark, 0),
+    kontrastowyJasny: dla(Brightness.light, 1),
+    kontrastowyCiemny: dla(Brightness.dark, 1),
+  );
+}
+
 /// Czeka na koniec wczytywania, także nieudanego: po błędzie odczytu
 /// wybór i tak ma się dać zmienić.
 Future<void> _poWczytaniu(Future<Object?> wczytanie) =>
```

Po zmianie uruchom `dart run build_runner build`, który wygeneruje `ustawieniaWygladuProvider` i `motywyProvider`. W `lib/main.dart` wygląd dochodzi do odczytów przed pierwszą klatką, w tym samym `try` co język i tryb:

```dart nocheck
    await kontener.read(ustawieniaWygladuProvider.future);
```

`AplikacjaTablicy` w `lib/ui/aplikacja.dart` importuje `../wspolne/pseudo.dart` i `ustawienia/wyglad.dart` zamiast `../wspolne/motyw.dart`, a konstruktor dostaje parametr `delegaty`, który przyda się w testach z pseudolokalizacją (sekcja 7):

```dart nocheck
  const AplikacjaTablicy({super.key, this.delegaty = delegatyTekstow});

  /// Tłumaczenia; testy podstawiają tu pseudolokalizację.
  final List<LocalizationsDelegate<Object?>> delegaty;
```

`delegatyTekstow` z `lib/wspolne/pseudo.dart` to bez `--dart-define=PSEUDO=true` te same delegaty co `AppLocalizations.localizationsDelegates`, a z nim pseudolokalizacja w uruchomionej aplikacji. W `build` motywy przychodzą z providera, a `MaterialApp.router` dostaje nad sobą `MediaQuery` z ustawieniami:

```dart nocheck
    final wyglad = ref.watch(ustawieniaWygladuProvider).value ?? const Wyglad();
    final motywy = ref.watch(motywyProvider);
    return MediaQuery(
      // Nad MaterialApp (moduł 2.6): z tych danych wybiera on motyw
      // wysokiego kontrastu, a ekrany biorą z nich skalę tekstu.
      data: zUstawieniami(MediaQuery.of(context), wyglad),
      child: MaterialApp.router(
        routerConfig: ref.watch(routerProvider),
        onGenerateTitle: (context) => context.l10n.tytulAplikacji,
        theme: motywy.jasny,
        darkTheme: motywy.ciemny,
        highContrastTheme: motywy.kontrastowyJasny,
        highContrastDarkTheme: motywy.kontrastowyCiemny,
        themeMode: tryb,
        localizationsDelegates: delegaty,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: jezyk,
        debugShowCheckedModeBanner: false,
      ),
    );
```

</details>

## 5. Ekran ustawień

### Specyfikacja

- Ekran ustawień ma pod językiem i motywem nowe sekcje: kolor akcentu, skórka, rozmiar tekstu oraz przełączniki wysokiego kontrastu i większych kontrolek, każdy z jednozdaniowym opisem. Podgląd dat i liczb zostaje na końcu.
- Kolory akcentu to okrągłe próbki z podpowiedzią z nazwą koloru, którą czyta też czytnik ekranu. Wybrana próbka ma znaczek wyboru.
- Przy skórce marki próbki są wyłączone, a pod nimi stoi zdanie „Ta skórka ma własne kolory.”
- Procenty skali tekstu są w zapisie bieżącego języka, a nie sklejone z tekstu i znaku `%`.

### Wskazówki

- Nazwę koloru i nazwę skórki tłumacz przez `select` z identyfikatorem jako parametrem ([moduł 1.2](../01-jezyki/02-arb.md#2-rodzaj-gramatyczny-select-z-wartościami-z-enum)), a wartości opisz w `x-wartosci` ([moduł 1.7](../01-jezyki/07-proces.md#wartości-select-dlaczego-nie-porównywać-z-szablonem)). Kontrola spójności zgłosi wtedy gałąź z wartością spoza listy, czyli literówkę, przez którą tekst po cichu spadłby do `other`.
- Próbkę akcentu najprościej zbudować z `IconButton.filled` z `isSelected`: przycisk daje fokus, podpowiedź i semantykę, a `selectedIcon` znaczek wyboru.
- Procenty formatuje `NumberFormat.percentPattern` z językiem z `l10n.localeName` ([moduł 1.3](../01-jezyki/03-formaty.md)).

<details><summary>Rozwiązanie referencyjne: ekran ustawień</summary>

Nowe teksty dopisz na końcu szablonu i angielskiego pliku. Pierwsza linia bloku polskiego to wyjątek: zmienia istniejący opis `@projektyRola`, który dostaje `x-wartosci`. Bez listy wartości kontrola spójności z sekcji 7 pomija `select`, bo nie wie, co jest literówką, więc gałęzie ról w nowym pliku arabskim nie byłyby sprawdzone. Plik `lib/l10n/app_pl.arb`:

```json
  "@projektyRola": {"description": "Rola użytkownika w projekcie (moduł 2.2)", "placeholders": {"rola": {"type": "String", "x-wartosci": ["owner", "editor", "viewer"]}}},
  "ustawieniaAkcent": "Kolor akcentu",
  "@ustawieniaAkcent": {"description": "Nagłówek wyboru koloru, z którego powstaje paleta aplikacji"},
  "ustawieniaKolor": "{kolor, select, niebieski{niebieski} turkusowy{turkusowy} zielony{zielony} pomaranczowy{pomarańczowy} czerwony{czerwony} fioletowy{fioletowy} other{{kolor}}}",
  "@ustawieniaKolor": {"description": "Nazwa koloru akcentu: podpowiedź kółka z kolorem i etykieta dla czytnika ekranu", "placeholders": {"kolor": {"type": "String", "x-wartosci": ["niebieski", "turkusowy", "zielony", "pomaranczowy", "czerwony", "fioletowy"]}}},
  "ustawieniaAkcentSkorki": "Ta skórka ma własne kolory.",
  "@ustawieniaAkcentSkorki": {"description": "Pod wyłączonym wyborem koloru akcentu, gdy wybrana skórka ma stałą paletę marki"},
  "ustawieniaSkorka": "Skórka",
  "@ustawieniaSkorka": {"description": "Nagłówek wyboru skórki: zestawu kolorów i kształtów"},
  "ustawieniaNazwaSkorki": "{skorka, select, domyslna{Domyślna} ostra{Ostre narożniki} marka{Zielona Dolina (marka klienta)} other{{skorka}}}",
  "@ustawieniaNazwaSkorki": {"description": "Nazwa skórki na liście wyboru; „Zielona Dolina” to nazwa własna klienta", "placeholders": {"skorka": {"type": "String", "x-wartosci": ["domyslna", "ostra", "marka"]}}},
  "ustawieniaWiekszeKontrolki": "Większe kontrolki",
  "@ustawieniaWiekszeKontrolki": {"description": "Przełącznik większych przycisków i pól"},
  "ustawieniaWiekszeKontrolkiOpis": "Wyższe przyciski i pola, cele kliknięcia co najmniej 48 pikseli. Wygodniejsze na ekranie dotykowym.",
  "@ustawieniaWiekszeKontrolkiOpis": {"description": "Podpis przełącznika większych kontrolek"},
  "ustawieniaRozmiarTekstu": "Rozmiar tekstu",
  "@ustawieniaRozmiarTekstu": {"description": "Nagłówek wyboru skali tekstu; opcje to „Jak w systemie” i procenty"},
  "ustawieniaWysokiKontrast": "Wysoki kontrast",
  "@ustawieniaWysokiKontrast": {"description": "Przełącznik motywu o wyższym kontraście kolorów"},
  "ustawieniaWysokiKontrastOpis": "Ciemniejszy tekst i wyraźniejsze krawędzie. Włączony także wtedy, gdy wysoki kontrast zgłasza system.",
  "@ustawieniaWysokiKontrastOpis": {"description": "Podpis przełącznika wysokiego kontrastu"}
```

Plik `lib/l10n/app_en.arb`:

```json
  "ustawieniaAkcent": "Accent color",
  "ustawieniaKolor": "{kolor, select, niebieski{blue} turkusowy{teal} zielony{green} pomaranczowy{orange} czerwony{red} fioletowy{purple} other{{kolor}}}",
  "ustawieniaAkcentSkorki": "This skin has its own colors.",
  "ustawieniaSkorka": "Skin",
  "ustawieniaNazwaSkorki": "{skorka, select, domyslna{Default} ostra{Sharp corners} marka{Green Valley (client brand)} other{{skorka}}}",
  "ustawieniaWiekszeKontrolki": "Larger controls",
  "ustawieniaWiekszeKontrolkiOpis": "Taller buttons and fields, click targets of at least 48 pixels. Easier on a touch screen.",
  "ustawieniaRozmiarTekstu": "Text size",
  "ustawieniaWysokiKontrast": "High contrast",
  "ustawieniaWysokiKontrastOpis": "Darker text and clearer edges. Also on when the system asks for high contrast."
```

Plik `lib/ui/ustawienia/ekran_ustawien.dart` importuje dodatkowo `../../wspolne/skorki.dart` i `wyglad.dart`. Na początku `build` dochodzą wygląd, jedna lokalna funkcja do każdej jego zmiany i format procentów:

```dart nocheck
    final wyglad = ref.watch(ustawieniaWygladuProvider).value ?? const Wyglad();
    void zmien(Wyglad Function(Wyglad) zmiana) =>
        ref.read(ustawieniaWygladuProvider.notifier).zmien(zmiana);
    final procent = NumberFormat.percentPattern(l10n.localeName);
    const odstep = SizedBox(height: 24);
```

Wybór języka zmienia się z `SegmentedButton` na `RadioGroup<Locale?>` z `RadioListTile` (`groupValue: jezyk`, ta sama metoda `ustaw`). Z arabskim byłyby cztery segmenty, a już trzy segmenty motywu łamią etykiety w pseudolokalizacji na trzy linie (golden w sekcji 8). Lista radiowa ma miejsce na każdą długość tekstu. Nowe sekcje stoją między motywem a podglądem formatów:

```dart nocheck
              odstep,
              Text(l10n.ustawieniaAkcent, style: naglowek),
              const SizedBox(height: 8),
              WyborAkcentu(
                wyglad: wyglad,
                onWybor: (akcent) => zmien((w) => w.copyWith(akcent: akcent)),
              ),
              odstep,
              Text(l10n.ustawieniaSkorka, style: naglowek),
              RadioGroup<String>(
                groupValue: wyglad.skorka,
                onChanged: (id) => zmien((w) => w.copyWith(skorka: id)),
                child: Column(
                  children: [
                    for (final s in skorki)
                      RadioListTile<String>(
                        value: s.id,
                        title: Text(l10n.ustawieniaNazwaSkorki(s.id)),
                      ),
                  ],
                ),
              ),
              odstep,
              Text(l10n.ustawieniaRozmiarTekstu, style: naglowek),
              RadioGroup<double?>(
                groupValue: wyglad.skalaTekstu,
                onChanged: (skala) =>
                    zmien((w) => w.copyWith(skalaTekstu: skala)),
                child: Column(
                  children: [
                    for (final skala in skaleTekstu)
                      RadioListTile<double?>(
                        value: skala,
                        title: Text(switch (skala) {
                          null => l10n.ustawieniaJakWSystemie,
                          final s => procent.format(s),
                        }),
                      ),
                  ],
                ),
              ),
              SwitchListTile(
                title: Text(l10n.ustawieniaWysokiKontrast),
                subtitle: Text(l10n.ustawieniaWysokiKontrastOpis),
                value: wyglad.wysokiKontrast,
                onChanged: (wlaczony) =>
                    zmien((w) => w.copyWith(wysokiKontrast: wlaczony)),
              ),
              SwitchListTile(
                title: Text(l10n.ustawieniaWiekszeKontrolki),
                subtitle: Text(l10n.ustawieniaWiekszeKontrolkiOpis),
                value: wyglad.wiekszeKontrolki,
                onChanged: (wlaczone) =>
                    zmien((w) => w.copyWith(wiekszeKontrolki: wlaczone)),
              ),
```

Próbka akcentu pokazuje kolory, które z tego akcentu zbuduje `fromSeed`: tło `primary` i znaczek `onPrimary`. Znaczek ma więc zawsze kontrast z tłem, także w ciemnym motywie, gdzie próbki są jaśniejsze. Pusty `SizedBox` jako ikona utrzymuje rozmiar przycisku bez znaczka. Klasa stoi w tym samym pliku, pod `EkranUstawien`:

```dart nocheck
/// Kolory akcentu jako okrągłe próbki. Skórka marki ma własny kolor,
/// więc przy niej wybór jest wyłączony.
class WyborAkcentu extends StatelessWidget {
  const WyborAkcentu({super.key, required this.wyglad, required this.onWybor});

  final Wyglad wyglad;
  final ValueChanged<String> onWybor;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final marka = skorka(wyglad.skorka).marka != null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final MapEntry(key: nazwa, value: kolor) in akcenty.entries)
              _probka(context, nazwa, kolor, wylaczony: marka),
          ],
        ),
        if (marka) ...[
          const SizedBox(height: 8),
          Text(l10n.ustawieniaAkcentSkorki),
        ],
      ],
    );
  }

  /// Próbka w kolorach, które z tego akcentu zrobi fromSeed: tło
  /// primary, znaczek wyboru onPrimary, więc znaczek ma zawsze kontrast.
  Widget _probka(
    BuildContext context,
    String nazwa,
    Color kolor, {
    required bool wylaczony,
  }) {
    final schemat = ColorScheme.fromSeed(
      seedColor: kolor,
      brightness: Theme.of(context).brightness,
    );
    return IconButton.filled(
      tooltip: context.l10n.ustawieniaKolor(nazwa),
      isSelected: !wylaczony && wyglad.akcent == nazwa,
      onPressed: wylaczony ? null : () => onWybor(nazwa),
      style: IconButton.styleFrom(
        backgroundColor: schemat.primary,
        foregroundColor: schemat.onPrimary,
      ),
      icon: const SizedBox.square(dimension: 24),
      selectedIcon: const Icon(Icons.check),
    );
  }
}
```

Ekran jest teraz dłuższy niż domyślne okno testu 800×600, więc stary test w `test/ui/ustawienia_test.dart` nie widzi podglądu dat na końcu listy. Dostaje okno 800×1600 (`tester.view.physicalSize` z `devicePixelRatio = 1` i `addTearDown(tester.view.reset)`), a „Jak w systemie” występuje w nim trzy razy zamiast dwóch: przy języku, motywie i rozmiarze tekstu.

</details>

Po arabsku ze skórką marki ekran wygląda tak. Wyłączone próbki rysuje domyślny styl Material 3 (`onSurface` z kryciem 12%), więc ich kolorów nie widać, a kształt jest kwadratowy, bo skórka ma promień 8:

![Ekran ustawień po arabsku, od prawej do lewej, w ciemnym motywie ze skórką marki: nagłówki i opcje wyrównane do prawej, przyciski radiowe po prawej stronie etykiet; zaznaczone العربية; przełącznik motywu z wybranym ciemnym po lewej; sześć szarych kwadratowych próbek koloru i pod nimi zdanie „لهذا النمط ألوانه الخاصة.”; w sekcji skórki zaznaczona الوادي الأخضر (علامة العميل); zielone znaczki wyboru](img/m3_1_ustawienia_ar.png)

Ta sama skórka na ekranie projektu „Dom”. Tytuły zadań są danymi z serwera, więc zostają po polsku; strzałka „wstecz” wskazuje w prawo, a strzałki szczegółów w lewo:

![Ekran projektu Dom po arabsku w oknie 1100 px, ciemny motyw ze skórką marki: lista dziesięciu zadań po prawej z polami wyboru po prawej stronie tytułów, pięć pierwszych zrobionych z zielonym znaczkiem, zielony przycisk إضافة obok pola nowego zadania; po lewej napis اختر مهمة من القائمة; na pasku zielona ikona chmury połączenia na żywo](img/m3_1_projekt_ar.png)

## 6. Testy wyglądu

### Specyfikacja

Testy sprawdzają model (zapis, odczyt, nieznane wartości), motywy (kontrast statusów, kontrast wybranego wiersza, wysoki kontrast z ustawień i z systemu, skala, rozmiar kontrolek) i ekran ustawień (zapis akcentu, skórka marki). Cała aplikacja uruchamia się w nich z zapisanym wyglądem, w wybranym języku i oknie.

### Wskazówki

- Jeden pomocnik `pokaz()` przyda się w testach wyglądu, tekstów i goldenów. Zapisuje tryb i wygląd w `SharedPreferencesAsync` przed startem, tak jakby użytkownik wybrał je wcześniej, i loguje Alę w atrapie serwera z części 2.
- Test z kontrastem i goldeny potrzebują prawdziwych krojów ([moduł 2.7](../02-motywy/07-golden.md#3-czcionki-w-goldenach)). Pliki z `test/fonty` skopiuj z `jezyki_i_motywy` razem z licencjami.
- Na desktopie `IconButton` ma domyślnie 40×40 pikseli (gęstość kompaktowa), a z większymi kontrolkami 48×48. `TargetPlatformVariant.only(TargetPlatform.macOS)` uruchamia test jak na desktopie.
- Kontrast tekstu na ekranie sprawdza `textContrastGuideline` ([moduł 2.6](../02-motywy/06-dostepnosc.md#kontrast-etykiety-i-cele-kliknięcia)).

<details><summary>Rozwiązanie referencyjne: testy wyglądu</summary>

`test/golden/fonty.dart` to `test/m2_7/fonty.dart` z [modułu 2.7](../02-motywy/07-golden.md#3-czcionki-w-goldenach) z importem `package:tablica/ui/ustawienia/ustawienia.dart` i inną funkcją `zFontamiTestu`: zapasowy krój arabski dostają wszystkie cztery motywy aplikacji, a nie jeden.

```dart nocheck
/// Motywy aplikacji, w których znaki spoza Roboto (pismo arabskie)
/// biorą się z Noto: test nie szuka zapasowych krojów sam.
Motywy zFontamiTestu(Motywy m) {
  ThemeData zFontami(ThemeData motyw) => motyw.copyWith(
    textTheme: motyw.textTheme.apply(
      fontFamilyFallback: const ['Noto Sans Arabic'],
    ),
  );
  return (
    jasny: zFontami(m.jasny),
    ciemny: zFontami(m.ciemny),
    kontrastowyJasny: zFontami(m.kontrastowyJasny),
    kontrastowyCiemny: zFontami(m.kontrastowyCiemny),
  );
}
```

Pomocnik `pokaz()` stoi obok goldenów, ale korzystają z niego wszystkie testy z tego modułu. Motywy z zapasowym krojem podstawia `overrideWith` na `motywyProvider`: nadpisanie woła oryginalną funkcję `motywy(ref)`, więc zależność od wyglądu zostaje.

```dart
// plik: test/golden/pomocnicze.dart
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tablica/dane/api.dart';
import 'package:tablica/l10n/app_localizations.dart';
import 'package:tablica/sesja/sesja.dart';
import 'package:tablica/ui/aplikacja.dart';
import 'package:tablica/ui/ustawienia/ustawienia.dart';
import 'package:tablica/ui/ustawienia/wyglad.dart';
import 'package:tablica/wspolne/pseudo.dart';

import '../atrapa_serwera.dart';
import '../pomocnicze.dart';
import 'fonty.dart';

/// Goldeny zależą od systemu, więc każdy ma swój katalog (moduł 2.7).
final katalog = 'goldeny/${Platform.operatingSystem}';

/// Bez katalogu dla tego systemu testy są pomijane, chyba że właśnie
/// tworzysz goldeny (--update-goldens).
final brakGoldenow =
    !autoUpdateGoldenFiles && !Directory('test/golden/$katalog').existsSync();

/// Uruchamia aplikację pod [adres] (z zalogowaną Alą), w języku systemu
/// [jezyk], z zapisanym trybem i wyglądem. Motywy mają zapasowy krój
/// arabski; same kroje ładuje wczytajFonty.
Future<void> pokaz(
  WidgetTester tester, {
  required String adres,
  required Size rozmiar,
  String jezyk = 'pl',
  ThemeMode tryb = ThemeMode.light,
  Wyglad wyglad = const Wyglad(),
  bool pseudo = false,
  bool zalogowana = true,
}) async {
  tester.view
    ..physicalSize = rozmiar
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  tester.platformDispatcher
    ..localesTestValue = [Locale(jezyk)]
    ..defaultRouteNameTestValue = adres;
  addTearDown(tester.platformDispatcher.clearLocalesTestValue);
  addTearDown(tester.platformDispatcher.clearDefaultRouteNameTestValue);
  // Wybór z poprzedniego uruchomienia, jak u użytkownika.
  final preferencje = SharedPreferencesAsync();
  await preferencje.setString(TrybMotywu.klucz, tryb.name);
  await preferencje.setString(UstawieniaWygladu.klucz, wyglad.doJson());

  final serwer = AtrapaSerwera()
    ..dodajZadanie('Kupić mleko', zrobione: true)
    ..dodajZadanie('Zapłacić za prąd');
  final kontener = ProviderContainer.test(
    retry: bezPonawiania,
    overrides: [
      polaczenieTestowe(serwer.obsluz),
      bazaTestowa(),
      motywyProvider.overrideWith((ref) => zFontamiTestu(motywy(ref))),
    ],
  );
  await kontener.read(trybMotywuProvider.future);
  await kontener.read(ustawieniaWygladuProvider.future);
  if (zalogowana) {
    await kontener
        .read(sesjaProvider.notifier)
        .zaloguj('ala@example.com', AtrapaSerwera.haslo);
  }
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: kontener,
      child: AplikacjaTablicy(
        delegaty: pseudo
            ? const [PseudoDelegat(), ...GlobalMaterialLocalizations.delegates]
            : AppLocalizations.localizationsDelegates,
      ),
    ),
  );
  // Także koniec animacji motywu: inaczej zdjęcie starego (moduł 2.7).
  await tester.pumpAndSettle();
}
```

Testy wyglądu są w `test/wyglad/wyglad_test.dart`, w trzech grupach. Grupa „zapis” sprawdza model bez Fluttera: `Wyglad.zJson(w.doJson()) == w`, nieznane wartości (`"akcent": "rozowy"`, `"skalaTekstu": 1.25`, `"wysokiKontrast": "tak"`), skalę zapisaną jako `2`, zepsuty JSON i `[]` oraz zapis w jednym `ProviderContainer.test()` i odczyt w drugim. Grupa „ekran ustawień” stuka próbkę `find.byTooltip('zielony')` i skórkę marki, a potem porównuje `primary` ekranu z motywem z tych samych parametrów.

Na początku pliku, pod importami (`flutter_riverpod`, `flutter_test`, `material_ui`, `shared_preferences`, pliki `ustawienia`, `wyglad`, `motyw`, `skorki` i `tokeny` z pakietu `tablica` oraz `../golden/pomocnicze.dart` i `../pomocnicze.dart`), stoją trzy pomocnicze definicje:

```dart nocheck
/// Współczynnik kontrastu WCAG dwóch kolorów (moduł 2.4).
double kontrast(Color a, Color b) {
  final (x, y) = (a.computeLuminance(), b.computeLuminance());
  return (x > y ? x + 0.05 : y + 0.05) / (x > y ? y + 0.05 : x + 0.05);
}

/// Motyw, który widzi widget znaleziony przez [szukany].
ThemeData motywEkranu(WidgetTester tester, Finder szukany) =>
    Theme.of(tester.element(szukany));

/// Jasny i ciemny motyw, zwykły i wysoki kontrast.
final wariantyKontrastu = ValueVariant({
  for (final tryb in [ThemeMode.light, ThemeMode.dark])
    for (final wysoki in [false, true]) (tryb, wysoki),
});
```

Najważniejsza jest grupa „motywy”. Pierwszy test liczy kontrast WCAG dla wszystkich akcentów i marki, obu jasności i obu poziomów kontrastu: 7 kolorów × 2 × 2 × 2 statusy × 2 tła, czyli 112 par:

```dart nocheck
    test('statusy czytelne na tle w każdym akcencie i skórce', () {
      final zrodla = [...akcenty.values, for (final s in skorki) ?s.marka];
      for (final zrodlo in zrodla) {
        for (final jasnosc in Brightness.values) {
          for (final poziom in [0.0, 1.0]) {
            final m = motyw(jasnosc, zrodlo: zrodlo, kontrast: poziom);
            final statusy = m.extension<KoloryStatusow>()!;
            for (final status in [statusy.sukces, statusy.ostrzezenie]) {
              // Tekst „Czeka na wysłanie” na tle listy i wybranego wiersza.
              for (final tlo in [
                m.colorScheme.surface,
                m.colorScheme.surfaceContainerHighest,
              ]) {
                expect(
                  kontrast(status.kolor, tlo),
                  greaterThanOrEqualTo(4.5),
                  reason: '$zrodlo $jasnosc $poziom',
                );
              }
            }
          }
        }
      }
    });
```

Drugi to test, który znalazł błąd z pułapki w sekcji 3. Uruchamia szeroki ekran zadań z otwartym zadaniem, czyli z wybranym wierszem, w czterech wariantach `(tryb, wysoki kontrast)` z `ValueVariant`:

```dart nocheck
    testWidgets('wybrany wiersz czytelny także w wysokim kontraście', (
      tester,
    ) async {
      final (tryb, wysoki) = wariantyKontrastu.currentValue!;
      final semantyka = tester.ensureSemantics();
      await pokaz(
        tester,
        adres: '/projekty/1?zadanie=1',
        rozmiar: const Size(1280, 800),
        tryb: tryb,
        wyglad: Wyglad(wysokiKontrast: wysoki),
      );
      await expectLater(tester, meetsGuideline(textContrastGuideline));
      semantyka.dispose();
      await rozbierz(tester);
    }, variant: wariantyKontrastu);
```

Pozostałe testy grupy przełączają wysoki kontrast w ustawieniach i przez `FakeAccessibilityFeatures(highContrast: true)`, sprawdzają, że skala 2,0 z ustawień zastępuje systemowe 1,5 (`MediaQuery.textScalerOf`), i mierzą `IconButton` z ikoną ustawień: 40×40 bez większych kontrolek i 48×48 z nimi.

</details>

## 7. Kontrola tekstów

### Specyfikacja

- Jedno polecenie, `sh tool/ci.sh`, generuje tłumaczenia i pseudolokalizację, sprawdza pliki ARB, uruchamia analizę, testy i osobno goldeny. Kończy się błędem przy pierwszym problemie.
- Testy sprawdzają, że pliki ARB są spójne, wygenerowana pseudolokalizacja jest aktualna, arabski ma wszystkie formy liczby mnogiej, a język zapasowy to angielski.
- Każdy ekran aplikacji przechodzi bez błędów układu i bez uciętych tekstów w pseudolokalizacji oraz przy tekście 200% po polsku, angielsku i arabsku.

### Wskazówki

- `spojnosc_arb.dart` i `generator_pseudo.dart` z [modułu 1.7](../01-jezyki/07-proces.md) skopiuj do `tool/` bez zmian. Są czystym Dartem, więc korzystają z nich i skrypty, i testy. Zmieniają się tylko importy w skryptach.
- `PseudoDelegat` z [modułu 1.7](../01-jezyki/07-proces.md#4-pseudolokalizacja) skopiuj do `lib/wspolne/pseudo.dart` bez zmian.
- Ucięte teksty wykrywa `RenderParagraph.didExceedMaxLines` ([moduł 2.6](../02-motywy/06-dostepnosc.md#tekst-200-w-każdej-skórce-i-języku)). Tytuł paska aplikacji Flutter ogranicza celowo, więc pomiń go.

> **Pułapka:** `tool/spojnosc_arb.dart` ma publiczną funkcję `rozbierz` (rozbiór komunikatu ICU), a `test/pomocnicze.dart` z części 2 ma `rozbierz(tester)` (rozbiórkę aplikacji po teście). Test, który importuje oba pliki, nie przechodzi analizy:
>
> ```
> The name 'rozbierz' is defined in the libraries 'file:///…/tablica/test/pomocnicze.dart' and 'file:///…/tablica/tool/spojnosc_arb.dart'. Try using 'as prefix' for one of the import directives, or hiding the name from all but one of the imports. - ambiguous_import
> ```
>
> Kopie z modułu 1.7 mają zostać bez zmian, więc test importuje z `spojnosc_arb.dart` tylko to, czego potrzebuje: `show PlikArb, sprawdzSpojnosc`.

> **Pułapka:** pseudolokalizacja i tekst 200% naraz to za dużo nawet dla ekranu, który osobno znosi jedno i drugie. Test, który sprawdza oba naraz w czcionce testowej `FlutterTest` (każdy znak jest w niej kwadratem o boku równym rozmiarowi czcionki), zgłasza na ekranach zadań i członków ucięte etykiety pól, `Actual: Set:['[Ñówé zádáñíé ~~~~~]']` i `['[É-máíl çzłóñká ~~~~~~]']`: etykieta pola jest jednoliniowa i ucina się wielokropkiem (`InputDecorator` buduje ją z `TextOverflow.ellipsis`). Na ekranie członków dochodzą `A RenderFlex overflowed by 18 pixels on the right.` i `…by 116 pixels on the bottom.`. Tekstów, które zobaczy użytkownik tablicy, to nie dotyczy: pseudolokalizacja udaje tłumaczenia dłuższe o 40%, a trzy prawdziwe języki aplikacji test sprawdza przy 200% osobno. Rozwiązanie sprawdza więc pseudolokalizację przy zwykłej skali, a 200% w trzech prawdziwych językach, i rysuje prawdziwymi krojami.

<details><summary>Rozwiązanie referencyjne: kontrola tekstów</summary>

Skrypt sprawdzania ARB to `tool/sprawdz_arb.dart` z modułu 1.7 z importem z sąsiedniego pliku zamiast z pakietu:

```diff
-import 'package:jezyki_i_motywy/m1_7/spojnosc_arb.dart';
+import 'spojnosc_arb.dart';
```

Generator pseudolokalizacji to wersja z [modułu 1.8](../01-jezyki/08-z-serwera.md) bez tłumaczeń z serwera, których tablica nie ma:

```dart
// plik: tool/generuj_pseudo.dart
import 'dart:io';

import 'generator_pseudo.dart';

/// Generuje lib/wspolne/pseudo_lokalizacje.dart. Uruchom z katalogu
/// projektu po każdym `flutter gen-l10n`:
/// dart run tool/generuj_pseudo.dart
void main() {
  final zrodlo = File('lib/l10n/app_localizations.dart').readAsStringSync();
  const cel = 'lib/wspolne/pseudo_lokalizacje.dart';
  File(cel).writeAsStringSync(generujPseudo(zrodlo));
  stdout.writeln('Zapisano $cel: ${skladowe(zrodlo).length} tekstów');
}
```

Wszystkie kroki razem, w `tool/ci.sh`:

```sh
#!/bin/sh
# Kontrola tłumaczeń i wyglądu przed scaleniem zmian. Uruchom z katalogu
# projektu: sh tool/ci.sh
# Argumenty skryptu trafiają do flutter test, np. sh tool/ci.sh -j 2
set -e
flutter gen-l10n
dart run tool/generuj_pseudo.dart
dart run tool/sprawdz_arb.dart
flutter analyze
flutter test --exclude-tags golden "$@"
# Testy golden osobno: ich błąd to zmiana wyglądu, a nie logiki.
flutter test --tags golden "$@"
```

Tag `golden` trzeba zadeklarować w `dart_test.yaml`, jak w module 2.7:

```yaml
tags:
  golden:
```

Testy tekstów są w `test/wyglad/teksty_test.dart`. Pierwsze dwa porównują wynik `sprawdzSpojnosc` z pustą listą i plik `pseudo_lokalizacje.dart` z wynikiem `generujPseudo` (jak w module 1.7). Ostatni uruchamia aplikację po arabsku, szuka zdania `'تم تسجيل الدخول باسم \u2068ala@example.com\u2069'` i sprawdza, że ma kierunek `TextDirection.rtl`, a tytuł paska stoi na prawo od przycisku odświeżania. Środkowe dwa sprawdzają liczbę mnogą i język zapasowy:

```dart nocheck
  test('arabska liczba mnoga: sześć form', () {
    final ar = lookupAppLocalizations(const Locale('ar'));
    expect(ar.zadaniaOczekujace(0), 'كل التغييرات على الخادم');
    expect(ar.zadaniaOczekujace(1), 'تغيير واحد بانتظار الإرسال');
    expect(ar.zadaniaOczekujace(2), 'تغييران بانتظار الإرسال');
    expect(ar.zadaniaOczekujace(3), '3 تغييرات بانتظار الإرسال');
    expect(ar.zadaniaOczekujace(11), '11 تغييرًا بانتظار الإرسال');
    expect(ar.zadaniaOczekujace(100), '100 تغيير بانتظار الإرسال');
  });

  test('język zapasowy: angielski, nie pierwszy alfabetycznie arabski', () {
    const niemiecki = [Locale('de')];
    expect(AppLocalizations.supportedLocales.first, const Locale('en'));
    expect(
      basicLocaleListResolution(niemiecki, AppLocalizations.supportedLocales),
      const Locale('en'),
    );
    // Bez preferred-supported-locales gen-l10n sortuje alfabetycznie.
    expect(
      basicLocaleListResolution(niemiecki, const [
        Locale('ar'),
        Locale('en'),
        Locale('pl'),
      ]),
      const Locale('ar'),
    );
  });
```

Test wszystkich ekranów, `test/wyglad/pseudo_test.dart`, przewija każdy z nich do końca i zbiera wyjątki oraz ucięte teksty. Ucięty tekst to akapit, który przekroczył limit linii, poza paskiem aplikacji:

```dart nocheck
/// Ekrany do sprawdzenia: adres i czy trzeba się zalogować.
const ekrany = [
  ('/logowanie', false),
  ('/projekty', true),
  ('/projekty/1', true),
  ('/projekty/1?zadanie=1', true),
  ('/projekty/1/czlonkowie', true),
  ('/ustawienia', true),
];

/// Teksty poza paskiem aplikacji ucięte wielokropkiem albo limitem linii
/// (moduł 2.6). Tytuł paska Flutter ogranicza celowo.
List<String> ucieteTeksty(WidgetTester tester) {
  final naPasku = tester
      .renderObjectList<RenderParagraph>(
        find.descendant(
          of: find.byType(AppBar),
          matching: find.byType(RichText),
        ),
      )
      .toSet();
  return [
    for (final akapit in tester.renderObjectList<RenderParagraph>(
      find.byType(RichText),
    ))
      if (akapit.didExceedMaxLines && !naPasku.contains(akapit))
        akapit.text.toPlainText(),
  ];
}
```

Funkcja `przejrzyjEkran` w pętli zbiera `tester.takeException()` i `ucieteTeksty`, a potem przeciąga pierwszy `Scrollable` o 300 pikseli w górę, aż `pixels` dojdzie do `maxScrollExtent`, i zwraca rekord `(wyjatki: …, uciete: …)`. Sześć adresów razy cztery warianty to 24 testy:

```dart nocheck
/// Warianty: pseudolokalizacja przy zwykłym tekście i trzy języki przy
/// tekście 200%.
const warianty = [
  (jezyk: 'pl', pseudo: true, skala: 1.0),
  (jezyk: 'pl', pseudo: false, skala: 2.0),
  (jezyk: 'en', pseudo: false, skala: 2.0),
  (jezyk: 'ar', pseudo: false, skala: 2.0),
];

void main() {
  // Prawdziwe kroje: w Ahem każdy znak jest kwadratem, a tekst dużo
  // szerszy niż w Roboto (moduł 2.6).
  setUpAll(wczytajFonty);

  for (final (adres, zalogowana) in ekrany) {
    for (final (:jezyk, :pseudo, :skala) in warianty) {
      final opis = pseudo ? 'pseudo' : '$jezyk ${(skala * 100).round()}%';
      testWidgets('$adres: $opis', (tester) async {
        tester.platformDispatcher.textScaleFactorTestValue = skala;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        await pokaz(
          tester,
          adres: adres,
          rozmiar: const Size(400, 800),
          jezyk: jezyk,
          pseudo: pseudo,
          zalogowana: zalogowana,
        );
        final wynik = await przejrzyjEkran(tester);
        expect(wynik.wyjatki, isEmpty);
        expect(wynik.uciete, isEmpty);
        await rozbierz(tester);
      });
    }
  }
}
```

</details>

Kroki generatora i kontroli ARB wypisują w `ci.sh`:

```
Zapisano lib/wspolne/pseudo_lokalizacje.dart: 93 tekstów
Pliki ARB: 3, klucze w szablonie: 93, uwagi: 0
```

## 8. Macierz goldenów

### Specyfikacja

- Trzy ekrany (lista projektów, szczegóły zadania i ustawienia) w trzech językach i dwóch jasnościach mają goldeny.
- Do tego ekran ustawień w wysokim kontraście (jasny i ciemny), szczegóły zadania ze skórką marki po arabsku w ciemnym motywie i ekran ustawień w pseudolokalizacji. Razem 22 obrazy.
- Goldeny powstają i są porównywane na jednym systemie, a na innych testy są pomijane. Obrazy różnic z nieudanych porównań nie trafiają do repozytorium.

### Wskazówki

- Katalog `goldeny/${Platform.operatingSystem}` i pomijanie testów tam, gdzie goldenów nie ma, opisuje [moduł 2.7](../02-motywy/07-golden.md#6-różne-systemy-różne-piksele).
- Okna goldenów są małe (szerokość 400), żeby obrazy były lekkie i pokazywały układ telefonu. Ekran ustawień w oknie 400×720 nie mieści się w całości; zdjęcie pokazuje jego początek.
- Przed zdjęciem `pumpAndSettle`, inaczej zdjęcie złapie animację zmiany motywu.
- Golden nie może zależeć od strefy czasowej komputera. Szczegóły zadania pokazują `updatedAt.toLocal()`, a atrapa serwera z części 2 daje północ UTC (`DateTime.utc(2026, 12, 14)`). Na zachód od Greenwich to jeszcze 13 grudnia i golden by się nie zgodził.

<details><summary>Rozwiązanie referencyjne: macierz goldenów</summary>

Plik `test/golden/golden_test.dart` zaczyna się jak w module 2.7 od `@Tags(['golden'])` i `library;`, a importuje `aplikacja.dart`, `wyglad.dart` oraz pomocnicze `../pomocnicze.dart` (`rozbierz`), `fonty.dart` i `pomocnicze.dart`. Macierz to trzy pętle:

```dart nocheck
/// Ekrany do zdjęć: nazwa, adres i rozmiar okna.
const ekrany = [
  ('projekty', '/projekty', Size(400, 320)),
  ('zadanie', '/projekty/1?zadanie=1', Size(400, 400)),
  ('ustawienia', '/ustawienia', Size(400, 720)),
];

Future<void> porownaj(WidgetTester tester, String nazwa) async {
  await expectLater(
    find.byType(AplikacjaTablicy),
    matchesGoldenFile('$katalog/$nazwa.png'),
  );
  await rozbierz(tester);
}

void main() {
  setUpAll(wczytajFonty);

  for (final (ekran, adres, rozmiar) in ekrany) {
    for (final jezyk in ['pl', 'en', 'ar']) {
      for (final tryb in [ThemeMode.light, ThemeMode.dark]) {
        final nazwa = '${ekran}_${jezyk}_${tryb.name}';
        testWidgets(nazwa, (tester) async {
          await pokaz(
            tester,
            adres: adres,
            rozmiar: rozmiar,
            jezyk: jezyk,
            tryb: tryb,
          );
          await porownaj(tester, nazwa);
        }, skip: brakGoldenow);
      }
    }
  }
```

Pod pętlą stoją cztery pojedyncze testy według tego samego wzoru, z `skip: brakGoldenow`: `ustawienia_kontrast_light` i `ustawienia_kontrast_dark` (`wyglad: const Wyglad(wysokiKontrast: true)`), `zadanie_marka_ar_dark` (`jezyk: 'ar'`, `tryb: ThemeMode.dark`, `wyglad: const Wyglad(skorka: 'marka')`) i `ustawienia_pseudo` (`pseudo: true`).

Obrazy różnic z `failures/` dostają wpis w `.gitignore`:

```diff
 
 # Adres serwera i CA dla --dart-define-from-file (moduł 4.1)
 local.json
+
+# Różnice z nieudanych testów golden
+**/failures/
```

Atrapa serwera (`test/atrapa_serwera.dart`) dostaje godzinę 12:00 UTC. Data lokalna wychodzi wtedy 14 grudnia w strefach od UTC−12 do UTC+11, czyli prawie wszędzie; wyjątkiem jest m.in. Nowa Zelandia (konkretną strefę sprawdzisz, uruchamiając testy np. z `TZ=Asia/Tokyo`). Zmiana w atrapie:

```diff
     due: termin,
     version: wersja,
-    updatedAt: DateTime.utc(2026, 12, 14),
+    updatedAt: DateTime.utc(2026, 12, 14, 12),
   );
```

Goldeny tworzy `flutter test --tags golden --update-goldens`. Obejrzyj każdy obraz, zanim go zatwierdzisz.

</details>

Dwa z 22 goldenów. Szczegóły zadania po arabsku ze skórką marki: data ostatniej zmiany ma arabskie cyfry, ikona kanału jest w kolorze ostrzeżenia, bo atrapa serwera w teście nie ma kanału na żywo:

![Golden zadanie_marka_ar_dark, 400×400: ciemny motyw, pasek z tytułem Dom i strzałką w prawo po prawej stronie, po lewej ikony ustawień, członków, odświeżenia i pomarańczowa przekreślona chmura; tytuł zadania Kupić mleko po prawej z ołówkiem po lewej; zaznaczone zielone pole منجزة; wiersz بلا موعد نهائي; wiersz z datą آخر تغيير على الخادم: ١٤ ديسمبر ٢٠٢٦](img/m3_1_golden_zadanie_marka_ar_dark.png)

Ekran ustawień w pseudolokalizacji: teksty z akcentami i w nawiasach są dłuższe, ale żaden nie jest ucięty, a nazwy języków zostają bez zmian, bo każdy język podpisuje się sam:

![Golden ustawienia_pseudo, 400×720: jasny motyw, nagłówki w nawiasach z tyldami jak [Ústáwíéñíá ~~~~] i [Jézýk ~~]; opcje [Ják w sýstémíé ~~~~~~], English, العربية, Polski; przełącznik motywu z trzema segmentami, w których etykiety łamią się na dwie i trzy linie; sześć okrągłych próbek akcentu z zaznaczoną niebieską; sekcja [Skórká ~~~] z opcjami [Dómýślñá ~~~~] i [Óstré ñáróżñíkí ~~~~~~]](img/m3_1_golden_ustawienia_pseudo.png)

Pełny przebieg `sh tool/ci.sh -j 2` kończy się dwiema liniami: `+148: All tests passed!` dla testów i `+22: All tests passed!` dla goldenów.

## 9. Czego nauczyła cię ta część

Ekran ustawień tablicy łączy wszystkie działy tej części: wybór języka i język zapasowy (1.1), teksty ARB z liczbą mnogą, `select` i formatami (1.2, 1.3), przełączanie i zapamiętywanie języka (1.4), pismo od prawej do lewej z izolacją danych (1.5), kontrolę tłumaczeń narzędziami (1.7), motyw z koloru źródłowego z tokenami (płynnie przechodzącymi dzięki `lerp`), akcentem i skórkami (2.1–2.5), dostępność wyglądu (2.6) i goldeny (2.7). Poza zakresem tablicy zostały języki na webie (1.6), tłumaczenia z serwera (1.8), skórki z plików i kolor akcentu systemu (2.4, 2.5).

## Ćwiczenia

### Ćwiczenie 1: Zapis z przyszłości (Przewidź wynik)

Nowsza wersja aplikacji zapisała wygląd, a użytkownik wrócił do wersji z tego modułu. W preferencjach pod kluczem `ustawienia.wyglad` jest:

```json
{"akcent": "rozowy", "skorka": "ostra", "skalaTekstu": 2, "wysokiKontrast": true}
```

Co pokaże ekran ustawień w sekcjach akcentu, skórki, rozmiaru tekstu, wysokiego kontrastu i większych kontrolek?

<details><summary>Odpowiedź</summary>

- **Akcent:** zaznaczona niebieska próbka. `rozowy` nie jest kluczem `akcenty`, więc `pole` zwraca wartość domyślną.
- **Skórka:** „Ostre narożniki”. Ta wartość jest znana i zostaje, mimo że akcent obok był nieznany.
- **Rozmiar tekstu:** 200%. `jsonDecode` czyta `2` jako `int`, pole ma typ `num?`, a `skaleTekstu.contains(2.0)` jest prawdziwe.
- **Wysoki kontrast:** włączony.
- **Większe kontrolki:** wyłączone, bo pola nie ma w zapisie.

Zapis zmienia się dopiero przy pierwszej zmianie na ekranie: wtedy `doJson` zapisze `"akcent": "niebieski"` i `"skalaTekstu": 2.0`.

</details>

### Ćwiczenie 2: `=0` zamiast `zero` (Znajdź błąd)

Tłumacz napisał w `app_ar.arb` pierwszą formę liczby mnogiej jako `=0{كل التغييرات على الخادم}` zamiast `zero{…}`. `flutter gen-l10n` przechodzi bez ostrzeżeń, ale `sh tool/ci.sh` zatrzymuje się na drugim kroku:

```
app_ar.arb: zadaniaOczekujace: plural {n}: brak form zero
Pliki ARB: 3, klucze w szablonie: 93, uwagi: 1
```

Czy w aplikacji widać jakąkolwiek różnicę? Czy kontrola ma rację?

<details><summary>Odpowiedź</summary>

W aplikacji różnicy nie ma. `gen-l10n` zamienia `=0` na ten sam parametr `zero:` funkcji `Intl.pluralLogic`, więc wygenerowany plik `app_localizations_ar.dart` jest bajt w bajt taki sam jak z `zero{…}`. Dla arabskiego kategoria `zero` obejmuje tylko liczbę 0, więc nawet znaczenie jest to samo.

Kontrola ma jednak rację, że zgłasza. Sprawdza ona kategorie CLDR, których wymaga język ([moduł 1.7](../01-jezyki/07-proces.md#skąd-wiadomo-jakich-form-wymaga-język)), a `=0` to konkretna wartość, nie kategoria. W języku, w którym kategoria obejmuje więcej liczb, ta sama zamiana zmieniłaby wynik. Poprawka to `zero{…}`, jak w pliku z sekcji 2.

</details>

### Ćwiczenie 3: Nowy akcent bez nazwy (Zadanie)

Ktoś dopisuje do `akcenty` kolor `'rozowy'`, ale zapomina o `ustawieniaKolor` w ARB. Kontrola spójności niczego nie zgłasza: sprawdza gałęzie `select` względem `x-wartosci`, a te się nie zmieniły. Podpowiedź próbki pokazuje wtedy surowy klucz `rozowy` w każdym języku (gałąź `other{{kolor}}`), a czytnik ekranu go odczytuje. Napisz test, który wykryje taki błąd dla akcentów i skórek, także wtedy, gdy `rozowy` trafi do `x-wartosci`, ale nie do angielskiego albo arabskiego pliku.

<details><summary>Rozwiązanie referencyjne</summary>

Kontrola spójności zna tylko pliki ARB. Test dokłada dwa sprawdzenia od strony kodu. Pierwsze czyta szablon jako JSON i porównuje `x-wartosci` z kluczami `akcenty` i identyfikatorami `skorki`. Drugie wywołuje tłumaczenia: brakująca gałąź `select` daje gałąź `other`, czyli sam klucz, a po angielsku i po arabsku żadna nazwa nie jest równa kluczowi. Po polsku jest („zielony”), dlatego polskiego test nie sprawdza w ten sposób.

```dart
// plik: test/wyglad/cwiczenia_test.dart
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tablica/l10n/app_localizations.dart';
import 'package:tablica/wspolne/skorki.dart';

/// Wartości `select` zapisane w szablonie ARB przy parametrze [parametr]
/// klucza [klucz].
List<Object?> wartosciSelect(String klucz, String parametr) {
  final szablon = jsonDecode(
    File('lib/l10n/app_pl.arb').readAsStringSync(),
  ) as Map<String, Object?>;
  final opis = szablon['@$klucz']! as Map<String, Object?>;
  final parametry = opis['placeholders']! as Map<String, Object?>;
  final wartosci = parametry[parametr]! as Map<String, Object?>;
  return wartosci['x-wartosci']! as List<Object?>;
}

void main() {
  // Ćwiczenie 3: kontrola spójności łapie literówki w gałęziach select,
  // ale nie wie, jakie wartości ma kod. Ten test pilnuje obu końców.
  test('ćwiczenie 3: akcenty i skórki mają nazwy w ARB', () {
    expect(wartosciSelect('ustawieniaKolor', 'kolor'), akcenty.keys.toList());
    expect(wartosciSelect('ustawieniaNazwaSkorki', 'skorka'), [
      for (final s in skorki) s.id,
    ]);
    // Brak gałęzi to gałąź other, czyli sam klucz. Po polsku nazwa bywa
    // równa kluczowi („zielony”), po angielsku i arabsku nigdy.
    for (final jezyk in ['en', 'ar']) {
      final l10n = lookupAppLocalizations(Locale(jezyk));
      for (final kolor in akcenty.keys) {
        expect(l10n.ustawieniaKolor(kolor), isNot(kolor), reason: jezyk);
      }
      for (final s in skorki) {
        expect(l10n.ustawieniaNazwaSkorki(s.id), isNot(s.id), reason: jezyk);
      }
    }
  });
}
```

Po dopisaniu `'rozowy'` do `akcenty` pierwsze `expect` się nie powiedzie, bo listy będą różne. Po usunięciu gałęzi `turkusowy{teal}` z `app_en.arb` (i `flutter gen-l10n`) test zgłasza:

```
  Expected: not 'turkusowy'
    Actual: 'turkusowy'
```

</details>

## Ściągawka

| Pojęcie / API | Co robi | Uwagi |
|---|---|---|
| `preferred-supported-locales: [en]` | pierwszy język `supportedLocales` | to język zapasowy |
| `required-resource-attributes: true` | opis każdego klucza w szablonie | błąd generatora |
| `izoluj(tekst)` | FSI + tekst + PDI | dane w zdaniu, nie w ARB |
| `zero{…}` zamiast `=0{…}` | kategoria CLDR | kontrola spójności wymaga kategorii |
| `x-wartosci` | wartości `select` w opisie | kontrola łapie literówki w gałęziach |
| `Blend.harmonize` | odcień statusu w stronę źródła | `material_color_utilities` |
| `DynamicSchemeVariant.fidelity` | paleta blisko koloru marki | skórka marki |
| `contrastLevel: 1` | paleta wysokiego kontrastu | kontenery zmieniają ton |
| `listTileTheme.selectedTileColor` | tło wybranego wiersza | `CheckboxListTile` ignoruje `selectedColor` z motywu |
| `VisualDensity.standard` + `padded` | cele 48 px na desktopie | domyślnie 40 px |
| `Wyglad.zJson` | odczyt pole po polu | nieznane pole: wartość domyślna |
| `MediaQuery` nad `MaterialApp` | skala i kontrast z ustawień | `highContrast` przez „lub” |
| `motywyProvider.overrideWith` | motywy z krojami testu | nadpisanie woła `motywy(ref)` |
| `show PlikArb, sprawdzSpojnosc` | import bez konfliktu nazw | `rozbierz` w dwóch plikach |
| pseudo przy 100%, języki przy 200% | test uciętych tekstów | razem nierealistyczne |
| `sh tool/ci.sh` | cała kontrola | goldeny osobnym krokiem |

## Podsumowanie

1. Arabski to plik ARB z sześcioma formami liczby mnogiej i izolacja danych w kodzie przy wywołaniu tłumaczenia. Testy szukające zdań z danymi muszą zawierać znaki izolacji, zapisane jako `\u2068` i `\u2069`. Język zapasowy ustawia `preferred-supported-locales`, bo inaczej byłby nim pierwszy alfabetycznie arabski.
2. Motyw tablicy to jedna funkcja z parametrami: kolor źródłowy z akcentu albo marki, wariant palety, kontrast, promień skórki i gęstość. Kolory statusów są tokenami w `ThemeExtension`, liczonymi z tych samych parametrów.
3. Wybór wyglądu to jeden model zapisany jako JSON, odczytywany pole po polu. Provider liczy z niego cztery motywy, a `MediaQuery` nad `MaterialApp` dokłada skalę i kontrast do ustawień systemu.
4. Test kontrastu na prawdziwym ekranie znalazł błąd, którego nie widać w zwykłym motywie: tło wybranego wiersza w wysokim kontraście. Poprawka jest w motywie, więc obejmuje wszystkie listy.
5. `tool/ci.sh` łączy kontrolę z całej części: spójność ARB, aktualną pseudolokalizację, analizę, testy tekstu 200% i pseudolokalizacji na każdym ekranie oraz 22 goldeny w trzech językach i dwóch jasnościach.

<!-- nawigacja -->

---

**Poprzedni moduł:** [2.7 Testy golden](../02-motywy/07-golden.md) · **Następna część:** [4. Flutter na desktopie: macOS i Linux](../../04-desktop/00-start/01-w-pigulce.md) · [Spis treści](../../README.md#część-3-języki-i-motywy)
