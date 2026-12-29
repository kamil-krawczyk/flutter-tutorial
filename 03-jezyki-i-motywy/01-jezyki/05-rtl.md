---
id: "1.5"
title: "Arabski: pismo od prawej do lewej"
difficulty: "intermediate"
section: "01-jezyki"
prerequisites:
  - "Przełączanie języka w trakcie działania"
---

# 1.5 Arabski: pismo od prawej do lewej

## Informacje o module

- **Poziom trudności:** intermediate
- **Wymagania wstępne:** [Przełączanie języka w trakcie działania](04-przelaczanie.md), [ARB w praktyce](02-arb.md), [Jak Flutter wybiera język](01-wybor-jezyka.md)
- **Cele nauki:**
  1. Dodać do aplikacji trzeci język i wiedzieć, które istniejące pliki i testy to zmienia
  2. Pisać arabską liczbę mnogą z sześcioma kategoriami i rozumieć, jak `intl` je wybiera
  3. Budować układ, który sam odwraca się dla pisma od prawej do lewej: `Directionality`, `EdgeInsetsDirectional`, `AlignmentDirectional`, `PositionedDirectional`, `BorderDirectional`
  4. Wiedzieć, które ikony odwracają się same, a które nie
  5. Świadomie wybierać cyfry łacińskie albo arabskie i znać różnicę między danymi `intl` a danymi Fluttera
  6. Wstawiać do tłumaczeń dane w innym kierunku pisma bez rozsypania zdania (izolacja kierunku)

---

Od modułu 0.1 tutorial zapowiada arabski. Moduł 1.1 ustawił język zapasowy tak, żeby arabski go nie przejął, a moduł 1.4 obiecał, że podgląd po arabsku sam ułoży się od prawej do lewej. Teraz dodasz ten język. Arabski różni się od polskiego i angielskiego trzema rzeczami naraz: pisze się go od prawej do lewej, ma sześć form liczby mnogiej, a w zdaniach arabskich często pojawiają się fragmenty łacińskie (imiona, nazwy projektów, adresy), które mają własny kierunek.

Obsługa takiego języka to coś więcej niż kolejny plik z tłumaczeniami. Ekran napisany z myślą o czytaniu od lewej po arabsku w dużej części odwróci się sam, ale każde `left` i `right` wpisane w odstępach zostanie na miejscu. Po polsku i angielsku takiego błędu nie widać wcale, więc da się go nosić w projekcie latami.

Zaczniesz od pliku `app_ar.arb` i od przeglądu tego, co jego dodanie zmienia w projekcie. Potem zbudujesz ekran dziennika, który w arabskim odwraca się cały: listę zdarzeń z sześcioma formami liczby mnogiej, porównanie odstępów fizycznych i logicznych, ikony kierunkowe, tekst mieszany i cyfry.

> **Tłumaczenie arabskie w tej części jest przykładowe.** Ma być zapisane w języku standardowym (MSA) i z poprawną liczbą mnogą, ale nie sprawdzał go zawodowy tłumacz. W prawdziwej aplikacji tłumaczenie powinien przygotować albo przejrzeć ktoś, dla kogo arabski jest językiem ojczystym.

## 1. Trzeci język

### Plik `app_ar.arb`

Plik arabski musi zawierać **wszystkie** klucze szablonu. Brakujący klucz nie jest błędem: generator wypisuje ostrzeżenie o nieprzetłumaczonych tekstach, a wygenerowana klasa dostaje tekst z szablonu. Szablonem jest polski plik, więc użytkownik arabski zobaczyłby w środku ekranu polskie zdanie, zapisane od lewej do prawej w układzie od prawej do lewej.

Zanim przejdziesz do pliku, zwróć uwagę na kilka cech tego tłumaczenia:

- **Szyk zdania.** W `arbZamknalProjekt` arabski zaczyna od czasownika: „أغلقت {kto} المشروع {projekt}”, dosłownie „zamknęła {kto} projekt {projekt}”. Parametry stoją tam, gdzie wymaga tego gramatyka, a nie tam, gdzie w szablonie.
- **Rodzaj.** Czasownik też ma rodzaj: „أضافت” (dodała) i „أضاف” (dodał), więc `select` po rodzaju przydaje się tak samo jak po polsku.
- **Inna budowa komunikatu.** W `arbDodalZadania` polski szablon ma `select` z `plural` wewnątrz, a liczba stoi w środku zdania. Po arabsku „nie dodała żadnego zadania” wymaga przeczenia przy czasowniku („لم تُضِف”), więc całe zdanie stoi w gałęzi `plural`. Tłumacz może zmienić strukturę komunikatu, o ile używa tych samych parametrów: każdy plik ARB generator analizuje osobno.
- **Nazwy API w nawiasach** zostają po łacinie, jak prosiły opisy kluczy.

Utwórz `lib/l10n/app_ar.arb`:

<details><summary>Pełny plik: <code>lib/l10n/app_ar.arb</code> (71 linii)</summary>

Treść pliku `lib/l10n/app_ar.arb`:

```json
{
  "@@locale": "ar",
  "tytulAplikacji": "اللغات والسمات",
  "startPowitanie": "المشروع جاهز. تحدّث بالبولندية والإنجليزية!",
  "wyborTytul": "من أين جاءت هذه اللغة؟",
  "wyborPreferowane": "لغات النظام أو المتصفح",
  "wyborWymuszony": "اللغة المفروضة عبر --dart-define=JEZYK",
  "wyborBrak": "لا شيء",
  "wyborObslugiwane": "لغات التطبيق (supportedLocales)",
  "wyborWybrany": "اللغة المختارة (Localizations.localeOf)",
  "wyborJezykTekstow": "لغة النصوص (AppLocalizations.localeName)",
  "wyborData": "تاريخ مختصر (MaterialLocalizations)",
  "arbTytul": "سجل الفريق",
  "arbSekcjaZdarzenia": "الأحداث",
  "arbSekcjaCzas": "وقت العمل",
  "arbSekcjaProjekt": "المشروع",
  "arbZamknalProjekt": "{rodzaj, select, zenski{أغلقت {kto} المشروع {projekt}} meski{أغلق {kto} المشروع {projekt}} other{أغلق أحدهم المشروع {projekt}}}",
  "arbDodalZadania": "{rodzaj, select, zenski{{liczba, plural, zero{لم تُضِف {kto} أي مهمة} one{أضافت {kto} مهمة واحدة} two{أضافت {kto} مهمتين} few{أضافت {kto} {liczba} مهام} many{أضافت {kto} {liczba} مهمة} other{أضافت {kto} {liczba} مهمة}}} meski{{liczba, plural, zero{لم يُضِف {kto} أي مهمة} one{أضاف {kto} مهمة واحدة} two{أضاف {kto} مهمتين} few{أضاف {kto} {liczba} مهام} many{أضاف {kto} {liczba} مهمة} other{أضاف {kto} {liczba} مهمة}}} other{{liczba, plural, zero{لم يُضِف أحد أي مهمة} one{أضاف أحدهم مهمة واحدة} two{أضاف أحدهم مهمتين} few{أضاف أحدهم {liczba} مهام} many{أضاف أحدهم {liczba} مهمة} other{أضاف أحدهم {liczba} مهمة}}}}",
  "arbCzasPracy": "{godziny, plural, zero{لم تُسجَّل أي ساعة عمل} one{تم تسجيل ساعة عمل واحدة} two{تم تسجيل ساعتَي عمل} few{تم تسجيل {godziny} ساعات عمل} many{تم تسجيل {godziny} ساعة عمل} other{تم تسجيل {godziny} ساعة عمل}}",
  "arbOstatniaZmiana": "آخر تعديل: {kiedy}",
  "arbBudzet": "ميزانية المشروع: {kwota}",
  "arbUkonczono": "{wszystkie, plural, zero{لا توجد مهام} one{اكتملت {ukonczone} من مهمة واحدة} two{اكتملت {ukonczone} من مهمتين} few{اكتملت {ukonczone} من {wszystkie} مهام} many{اكتملت {ukonczone} من {wszystkie} مهمة} other{اكتملت {ukonczone} من {wszystkie} مهمة}}",
  "formatyTytul": "التنسيقات في السجل",
  "formatySekcjaDaty": "التواريخ والأوقات",
  "formatySekcjaKiedy": "متى حدث ذلك؟",
  "formatySekcjaLiczby": "الأرقام والمبالغ",
  "formatySekcjaTekst": "النص",
  "formatyDataPelna": "التاريخ الكامل (yMMMMEEEEd)",
  "formatyDataKrotka": "التاريخ المختصر (yMd)",
  "formatyMiesiac": "الشهر مع السنة (yMMMM)",
  "formatyGodzinaIntl": "الوقت (DateFormat.jm)",
  "formatyGodzinaMaterial": "الوقت (TimeOfDay.format)",
  "formatyUtcBezZmiany": "وقت الخادم بتوقيت UTC، بدون toLocal()",
  "formatyUtcLokalnie": "وقت الخادم بعد toLocal()",
  "formatyPrzedChwila": "قبل لحظات",
  "formatyMinutTemu": "{minuty, plural, zero{الآن} one{قبل دقيقة} two{قبل دقيقتين} few{قبل {minuty} دقائق} many{قبل {minuty} دقيقة} other{قبل {minuty} دقيقة}}",
  "formatyGodzinTemu": "{godziny, plural, zero{قبل أقل من ساعة} one{قبل ساعة} two{قبل ساعتين} few{قبل {godziny} ساعات} many{قبل {godziny} ساعة} other{قبل {godziny} ساعة}}",
  "formatyDniTemu": "{dni, plural, zero{اليوم} one{قبل يوم} two{قبل يومين} few{قبل {dni} أيام} many{قبل {dni} يومًا} other{قبل {dni} يوم}}",
  "formatyWczoraj": "أمس",
  "formatyLiczba": "عدد (decimalPattern)",
  "formatyProcent": "التقدم (percentPattern)",
  "formatyKwotaPln": "الميزانية بالزلوتي (currency)",
  "formatyKwotaEur": "الميزانية باليورو (simpleCurrency)",
  "formatyKompakt": "الميزانية مختصرة (compactSimpleCurrency)",
  "formatySortowanieKod": "الترتيب عبر compareTo",
  "formatySortowaniePolskie": "الترتيب حسب الأبجدية البولندية",
  "formatyWielkie": "الأحرف الكبيرة (toUpperCase)",
  "przelaczTytul": "لغة التطبيق",
  "przelaczJakWSystemie": "لغة النظام",
  "przelaczTeraz": "حاليًا: {jezyk}",
  "przelaczNazwaJezyka": "العربية",
  "przelaczJezyk": "{kod, select, pl{البولندية} en{الإنجليزية} ar{العربية} other{{kod}}}",
  "przelaczNotatka": "ملاحظة للسجل",
  "przelaczPodglad": "بلغات أخرى",
  "przelaczSekcjaStan": "ما يراه التطبيق",
  "przelaczJezykiSystemu": "لغات النظام (didChangeLocales)",
  "przelaczWybrany": "لغة التطبيق (Localizations.localeOf)",
  "przelaczIntl": "لغة intl الافتراضية (Intl.defaultLocale)",
  "rtlTytul": "من اليمين إلى اليسار",
  "rtlSekcjaLiczbaMnoga": "صيغ الجمع",
  "rtlSekcjaUklad": "التخطيط: فعلي ومنطقي",
  "rtlFizyczny": "مسافة من اليسار (EdgeInsets.only)",
  "rtlLogiczny": "مسافة من البداية (EdgeInsetsDirectional)",
  "rtlSekcjaIkony": "الأيقونات",
  "rtlOdbita": "معكوسة في الكتابة من اليمين إلى اليسار",
  "rtlNieOdbita": "ثابتة دائمًا",
  "rtlSekcjaTekst": "نص مختلط",
  "rtlBezIzolacji": "اسم المشروع مُدرج كما هو",
  "rtlZIzolacja": "اسم المشروع معزول (FSI…PDI)",
  "rtlSekcjaCyfry": "الأرقام"
}
```

</details>

Wygeneruj klasy:

```console
$ flutter gen-l10n
Because l10n.yaml exists, the options defined there will be used instead.
To use the command line arguments, delete the l10n.yaml file in the Flutter project.
```

Generator nie zgłasza nieprzetłumaczonych tekstów i tworzy `app_localizations_ar.dart` z klasą `AppLocalizationsAr`. Plik zawiera już klucze `rtl…` ekranu z sekcji 4, których polski szablon jeszcze nie ma. Generator pomija je bez słowa: klucz spoza szablonu nie trafia do żadnej klasy. Tak samo przepadłby klucz z literówką w nazwie, dlatego [moduł 1.7](07-proces.md) doda skrypt, który takie klucze wykrywa. Lista języków aplikacji to teraz `en`, `ar`, `pl`: dzięki `preferred-supported-locales: [en]` z [modułu 1.1](01-wybor-jezyka.md#3-język-zapasowy) angielski zostaje językiem zapasowym, a arabski staje za nim, a nie na początku.

### Co jeszcze się zmienia

Nowy plik ARB to zmiana w miejscu wspólnym dla wszystkich modułów. Jeśli po module 1.1 powstał u ciebie test kolejności `supportedLocales`, teraz się nie powiedzie:

```console
$ flutter test -j 2
…
00:05 +84 -1: …/test/m1_1/fakty_test.dart: gen-l10n preferred-supported-locales: [en] stawia en na początku [E]
…
00:06 +99 -1: Some tests failed.
```

Test zauważył, że lista `supportedLocales` się zmieniła, i właśnie po to powstał. Tym razem zmiana jest zamierzona, więc poprawia się oczekiwanie:

```diff
 
   group('gen-l10n', () {
     test('preferred-supported-locales: [en] stawia en na początku', () {
-      expect(AppLocalizations.supportedLocales, enPl);
+      // Od modułu 1.5: arabski za angielskim, nie na początku.
+      expect(AppLocalizations.supportedLocales, [en, const Locale('ar'), pl]);
     });
     test('Locale("en_GB") to język o kodzie en_GB, nie en z regionem GB', () {
       expect(const Locale('en_GB').languageCode, 'en_GB');
```

Druga zmiana dotyczy komunikatu `przelaczJezyk` z [modułu 1.4](04-przelaczanie.md#teksty): bez gałęzi dla arabskiego polski ekran podpisałby nowy język samym kodem `ar` (gałąź `other`). Dopisz ją w `lib/l10n/app_pl.arb`:

```diff
   },
   "przelaczNazwaJezyka": "Polski",
   "@przelaczNazwaJezyka": {"description": "Nazwa TEGO języka zapisana w nim samym (nie tłumacz na inny język)"},
-  "przelaczJezyk": "{kod, select, pl{polski} en{angielski} other{{kod}}}",
+  "przelaczJezyk": "{kod, select, pl{polski} en{angielski} ar{arabski} other{{kod}}}",
   "@przelaczJezyk": {
     "description": "Nazwa języka o podanym kodzie w języku tego pliku",
     "placeholders": {"kod": {"type": "String", "example": "en"}}
```

i w `lib/l10n/app_en.arb`:

```diff
   "przelaczJakWSystemie": "System language",
   "przelaczTeraz": "Currently: {jezyk}",
   "przelaczNazwaJezyka": "English",
-  "przelaczJezyk": "{kod, select, pl{Polish} en{English} other{{kod}}}",
+  "przelaczJezyk": "{kod, select, pl{Polish} en{English} ar{Arabic} other{{kod}}}",
   "przelaczNotatka": "Log note",
   "przelaczPodglad": "In other languages",
   "przelaczSekcjaStan": "What the app sees",
```

Reszta dzieje się sama, bo wcześniejsze ekrany czytają języki z `AppLocalizations.supportedLocales`:

- ekran „Skąd ten język?” z modułu 1.1 pokazuje w wierszu języków aplikacji `en, ar, pl`,
- ekran wyboru języka z modułu 1.4 ma przycisk „العربية” z podpisem „arabski”, a w podglądzie zdarzenie po arabsku. Podgląd jest w `Localizations.override`, więc układa się od prawej do lewej w środku polskiego ekranu, jak zapowiadał moduł 1.4,
- `tlumaczeniaZRegionem` z ćwiczenia 3 modułu 1.3 nie zna arabskiego, więc oddaje go zwykłemu `lookupAppLocalizations`.

Po tych dwóch poprawkach wszystkie testy wcześniejszych modułów znów przechodzą.

## 2. Arabska liczba mnoga

Polski ma cztery kategorie liczby mnogiej, angielski dwie, arabski wszystkie sześć, które przewiduje ICU: `zero`, `one`, `two`, `few`, `many` i `other`. Regułę `intl` zapisuje w funkcji `_ar_rule` w `intl/lib/src/plural_rules.dart`:

| Kategoria | Warunek | Przykłady | Forma w `arbDodalZadania` |
|---|---|---|---|
| `zero` | n = 0 | 0 | لم تُضِف Ala أي مهمة (nie dodała żadnego zadania) |
| `one` | n = 1 | 1 | أضافت Ala مهمة واحدة (jedno zadanie) |
| `two` | n = 2 | 2 | أضافت Ala مهمتين (liczba podwójna, bez cyfry) |
| `few` | n % 100 od 3 do 10 | 3–10, 103–110 | أضافت Ala 3 مهام (liczba mnoga) |
| `many` | n % 100 od 11 do 99 | 11–99, 111–199 | أضافت Ala 11 مهمة (liczba pojedyncza) |
| `other` | reszta | 100–102, 200, 1,5 | أضافت Ala 100 مهمة (liczba pojedyncza) |

Kategorie wynikają z gramatyki. Arabski ma liczbę podwójną („مهمتين”, dwa zadania), po liczbach od 3 do 10 rzeczownik stoi w liczbie mnogiej („مهام”), a po liczbach od 11 do 99 i od 100 w liczbie pojedynczej („مهمة”), choć w różnych przypadkach, których w piśmie bez znaków samogłoskowych nie widać. Reguła patrzy na resztę z dzielenia przez 100, więc 103 to znów `few`, a 111 to `many`. Liczba ułamkowa (1,5 godziny w `arbCzasPracy`) nie spełnia żadnego warunku i trafia do `other`.

> **Pułapka:** brak gałęzi nie jest błędem, tylko cichym wyborem innej. `Intl.pluralLogic` (`intl/lib/intl.dart`) dla kategorii `zero` bez gałęzi `zero` zwraca `other` (`return zero ?? other;`), więc arabskie 0 bez gałęzi `zero` dałoby „أضافت Ala 0 مهمة”: zrozumiałe, ale nienaturalne. Działa to też w drugą stronę: `zero`, `one` i `two` są dla `pluralLogic` jednocześnie dokładnymi wartościami (`if (howMany == 0 && zero != null) return zero;`), więc gałąź `zero` dopisana do polskiego komunikatu też by zadziałała, choć polska reguła nigdy nie zwraca kategorii `zero` (polskie 0 to `many`, „0 zadań”).

## 3. Kierunek pisma: `Directionality`

Skąd widget wie, że ma się ułożyć od prawej do lewej? Z widgetu `Directionality`, który wstawia `Localizations`. Jego metoda `build` owija poddrzewo w `Directionality(textDirection: _textDirection, …)`, a `_textDirection` pochodzi z zasobów `WidgetsLocalizations` wczytanego języka (`flutter/lib/src/widgets/localizations.dart`). Dla `ar` to `TextDirection.rtl`, dla `pl` i `en` `TextDirection.ltr`. Każdy widget odczytuje kierunek przez `Directionality.of(context)`.

Większość widgetów robi z tą informacją to, czego się spodziewasz:

- `Row` układa dzieci od prawej, `ListTile` stawia `leading` przy prawej krawędzi, a `trailing` przy lewej, `AppBar` przenosi przycisk powrotu na prawo,
- `Text` bez `textAlign` wyrównuje do początku, czyli do prawej,
- `TextField` pisze od prawej, a kursor zaczyna przy prawej krawędzi.

Nie odwraca się nic, co podano **fizycznie**: lewo i prawo. `EdgeInsets.only(left: 48)` to odstęp z lewej także po arabsku. Dlatego Flutter ma dla każdej takiej klasy wersję **logiczną**, opisaną przez początek (`start`) i koniec (`end`), które `Directionality` zamienia na lewo albo prawo:

| Fizycznie (nie odwraca się) | Logicznie (odwraca się) |
|---|---|
| `EdgeInsets.only(left:, right:)`, `fromLTRB` | `EdgeInsetsDirectional.only(start:, end:)`, `fromSTEB` |
| `Alignment.centerLeft`, `topRight` | `AlignmentDirectional.centerStart`, `topEnd` |
| `Positioned(left:, right:)` | `PositionedDirectional(start:, end:)` |
| `Border(left:)` | `BorderDirectional(start:)` |
| `BorderRadius.only(topLeft:)` | `BorderRadiusDirectional.only(topStart:)` |

Zasada dla całej aplikacji: wszędzie, gdzie piszesz `left` albo `right`, zastanów się, czy chodzi o stronę ekranu, czy o początek i koniec tekstu. Prawie zawsze chodzi o to drugie. Wartości symetryczne (`EdgeInsets.all`, `EdgeInsets.symmetric`, `fromLTRB(16, 16, 16, 4)` z równymi bokami) są bezpieczne, bo po odwróceniu wyglądają tak samo. Fizyczne strony zostaw dla rzeczy związanych ze stroną ekranu, np. dla wykresu, którego oś czasu zawsze biegnie w prawo.

## 4. Ekran od prawej do lewej

### Teksty

Klucze arabskie dla tego ekranu są już w pliku z sekcji 1. Dopisz do `lib/l10n/app_pl.arb`:

```json
  "rtlTytul": "Od prawej do lewej",
  "@rtlTytul": {"description": "Tytuł ekranu z układem od prawej do lewej (moduł 1.5)"},
  "rtlSekcjaLiczbaMnoga": "Liczba mnoga",
  "@rtlSekcjaLiczbaMnoga": {"description": "Nagłówek listy zdarzeń z różnymi liczbami zadań"},
  "rtlSekcjaUklad": "Układ: fizyczny i logiczny",
  "@rtlSekcjaUklad": {"description": "Nagłówek sekcji porównującej odstępy left/right i start/end"},
  "rtlFizyczny": "Odstęp z lewej (EdgeInsets.only)",
  "@rtlFizyczny": {"description": "Przykład odstępu zawsze z lewej strony; nie tłumacz nazwy w nawiasie"},
  "rtlLogiczny": "Odstęp od początku (EdgeInsetsDirectional)",
  "@rtlLogiczny": {"description": "Przykład odstępu od początku tekstu (z prawej w arabskim); nie tłumacz nazwy w nawiasie"},
  "rtlSekcjaIkony": "Ikony",
  "@rtlSekcjaIkony": {"description": "Nagłówek sekcji ikon kierunkowych"},
  "rtlOdbita": "odbita w piśmie od prawej do lewej",
  "@rtlOdbita": {"description": "Podpis ikony, która odwraca się w języku pisanym od prawej do lewej"},
  "rtlNieOdbita": "zawsze taka sama",
  "@rtlNieOdbita": {"description": "Podpis ikony, która nie odwraca się w żadnym języku"},
  "rtlSekcjaTekst": "Tekst mieszany",
  "@rtlSekcjaTekst": {"description": "Nagłówek sekcji z tekstem w dwóch kierunkach pisma"},
  "rtlBezIzolacji": "Nazwa projektu wstawiona wprost",
  "@rtlBezIzolacji": {"description": "Etykieta zdania, do którego wstawiono nazwę projektu bez znaków izolacji"},
  "rtlZIzolacja": "Nazwa projektu w izolacji (FSI…PDI)",
  "@rtlZIzolacja": {"description": "Etykieta zdania z nazwą projektu otoczoną znakami izolacji kierunku; nie tłumacz skrótów w nawiasie"},
  "rtlSekcjaCyfry": "Cyfry",
  "@rtlSekcjaCyfry": {"description": "Nagłówek sekcji z liczbami i datami w różnych wariantach arabskiego"}
```

Dopisz do `lib/l10n/app_en.arb`:

```json
  "rtlTytul": "Right to left",
  "rtlSekcjaLiczbaMnoga": "Plurals",
  "rtlSekcjaUklad": "Layout: physical and logical",
  "rtlFizyczny": "Left padding (EdgeInsets.only)",
  "rtlLogiczny": "Start padding (EdgeInsetsDirectional)",
  "rtlSekcjaIkony": "Icons",
  "rtlOdbita": "mirrored in right-to-left scripts",
  "rtlNieOdbita": "always the same",
  "rtlSekcjaTekst": "Mixed text",
  "rtlBezIzolacji": "Project name inserted as is",
  "rtlZIzolacja": "Project name isolated (FSI…PDI)",
  "rtlSekcjaCyfry": "Digits"
```

Wygeneruj klasy (`flutter gen-l10n`).

### Zdarzenie: pasek, awatar z licznikiem i strzałka

Każde zdarzenie w dzienniku ma trzy elementy, które zależą od kierunku. Pasek w kolorze `primary` przy początku wiersza to `BorderDirectional` w `BoxDecoration`. Licznik zadań w rogu awatara to `Badge` w `Stack`, przypięty przez `PositionedDirectional` do górnego **końcowego** rogu: po polsku prawego, po arabsku lewego. `ListTile` sam przenosi awatar i strzałkę na właściwe strony.

```dart nocheck
    return DecoratedBox(
      // Pasek przy początku wiersza: z lewej po polsku, z prawej po arabsku.
      decoration: BoxDecoration(
        border: BorderDirectional(
          start: BorderSide(color: kolory.primary, width: 4),
        ),
      ),
      child: ListTile(
        leading: Stack(
          clipBehavior: Clip.none,
          children: [
            CircleAvatar(child: Text(ala.imie.characters.first)),
            PositionedDirectional(
              top: -4,
              end: -8,
              child: Badge(label: Text(licznik)),
            ),
          ],
        ),
```

### Odstęp fizyczny i logiczny obok siebie

Sekcja „Układ” pokazuje dwa paski z tym samym tekstem wyrównanym do początku (`AlignmentDirectional.centerStart`). Pierwszy ma odstęp `EdgeInsets.only(left: 48)`, drugi `EdgeInsetsDirectional.only(start: 48)`. Po polsku wyglądają tak samo. Po arabsku pierwszy odsuwa tekst od lewej krawędzi, po której nic nie ma, a tekst przy prawej krawędzi zostaje bez odstępu:

```dart nocheck
          // ❌ Odstęp fizyczny: z lewej także w arabskim.
          _Pasek(
            odstep: const EdgeInsets.only(left: 48),
            tekst: l10n.rtlFizyczny,
          ),
          _Pasek(
            odstep: const EdgeInsetsDirectional.only(start: 48),
            tekst: l10n.rtlLogiczny,
          ),
```

Pozostałe sekcje ekranu (ikony, tekst mieszany, cyfry) omawiają sekcje 5–7. Utwórz `lib/m1_5/rtl.dart`. Ekran importuje też `izolacja.dart` z funkcją `izoluj`, omówioną w sekcji 7: utwórz ten plik już teraz, kopiując go z tamtej sekcji.

<details><summary>Pełny plik: <code>lib/m1_5/rtl.dart</code> (191 linii)</summary>

```dart
// plik: lib/m1_5/rtl.dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' hide TextDirection;
import 'package:material_ui/material_ui.dart';

import '../m1_2/dziennik.dart';
import '../m1_3/jezyk_formatow.dart';
import '../wspolne/aplikacja.dart';
import 'izolacja.dart';

void main() {
  runApp(const ProviderScope(child: AplikacjaPrzykladu(ekran: EkranRtl())));
}

/// Liczby zadań, które w arabskim dają wszystkie sześć form.
const liczbyPrzykladowe = [0, 1, 2, 3, 11, 100];

/// Nazwa projektu, która kończy się znakami bez kierunku.
const projektPrzykladowy = 'C++';

/// Ikony z polem matchTextDirection równym true i false.
const ikonyPrzykladowe = {
  'arrow_forward': Icons.arrow_forward,
  'send': Icons.send,
  'help': Icons.help,
  'logout': Icons.logout,
};

/// Dziennik w układzie, który odwraca się dla arabskiego.
class EkranRtl extends StatelessWidget {
  const EkranRtl({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final jezyk = context.jezykFormatow;
    final motyw = Theme.of(context);
    final naglowek = motyw.textTheme.titleSmall?.copyWith(
      color: motyw.colorScheme.primary,
    );
    final chwila = DateTime(2026, 12, 24);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.rtlTytul)),
      body: ListView(
        children: [
          _Naglowek(l10n.rtlSekcjaLiczbaMnoga, styl: naglowek),
          for (final liczba in liczbyPrzykladowe)
            _Zdarzenie(
              tekst: l10n.arbDodalZadania(
                izoluj(ala.imie),
                ala.rodzaj.name,
                liczba,
              ),
              licznik: NumberFormat.decimalPattern(jezyk).format(liczba),
            ),
          _Naglowek(l10n.rtlSekcjaUklad, styl: naglowek),
          // ❌ Odstęp fizyczny: z lewej także w arabskim.
          _Pasek(
            odstep: const EdgeInsets.only(left: 48),
            tekst: l10n.rtlFizyczny,
          ),
          _Pasek(
            odstep: const EdgeInsetsDirectional.only(start: 48),
            tekst: l10n.rtlLogiczny,
          ),
          _Naglowek(l10n.rtlSekcjaIkony, styl: naglowek),
          for (final MapEntry(key: nazwa, value: ikona)
              in ikonyPrzykladowe.entries)
            ListTile(
              leading: Icon(ikona),
              title: Text(nazwa),
              subtitle: Text(
                ikona.matchTextDirection ? l10n.rtlOdbita : l10n.rtlNieOdbita,
              ),
            ),
          _Naglowek(l10n.rtlSekcjaTekst, styl: naglowek),
          ListTile(
            // ❌ Plusy na końcu nazwy przyjmą kierunek zdania.
            title: Text(
              l10n.arbZamknalProjekt(
                ala.imie,
                ala.rodzaj.name,
                projektPrzykladowy,
              ),
            ),
            subtitle: Text(l10n.rtlBezIzolacji),
          ),
          ListTile(
            title: Text(
              l10n.arbZamknalProjekt(
                izoluj(ala.imie),
                ala.rodzaj.name,
                izoluj(projektPrzykladowy),
              ),
            ),
            subtitle: Text(l10n.rtlZIzolacja),
          ),
          _Naglowek(l10n.rtlSekcjaCyfry, styl: naglowek),
          for (final wariant in {jezyk, 'ar_EG'})
            ListTile(
              title: Text(
                '${NumberFormat.decimalPattern(wariant).format(1234567.89)}'
                ' · ${DateFormat.yMMMMd(wariant).format(chwila)}',
              ),
              subtitle: Text(wariant),
            ),
        ],
      ),
    );
  }
}

/// Zdarzenie: awatar z licznikiem w rogu, tekst i strzałka do szczegółów.
class _Zdarzenie extends StatelessWidget {
  const _Zdarzenie({required this.tekst, required this.licznik});

  final String tekst;
  final String licznik;

  @override
  Widget build(BuildContext context) {
    final kolory = Theme.of(context).colorScheme;
    return DecoratedBox(
      // Pasek przy początku wiersza: z lewej po polsku, z prawej po arabsku.
      decoration: BoxDecoration(
        border: BorderDirectional(
          start: BorderSide(color: kolory.primary, width: 4),
        ),
      ),
      child: ListTile(
        leading: Stack(
          clipBehavior: Clip.none,
          children: [
            CircleAvatar(child: Text(ala.imie.characters.first)),
            PositionedDirectional(
              top: -4,
              end: -8,
              child: Badge(label: Text(licznik)),
            ),
          ],
        ),
        title: Text(tekst),
        trailing: const Icon(Icons.chevron_right),
      ),
    );
  }
}

/// Pasek z tekstem przesuniętym o [odstep]: porównanie left i start.
class _Pasek extends StatelessWidget {
  const _Pasek({required this.odstep, required this.tekst});

  final EdgeInsetsGeometry odstep;
  final String tekst;

  @override
  Widget build(BuildContext context) {
    final kolory = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: ColoredBox(
        color: kolory.surfaceContainerHighest,
        child: Padding(
          padding: odstep,
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: Text(tekst),
            ),
          ),
        ),
      ),
    );
  }
}

class _Naglowek extends StatelessWidget {
  const _Naglowek(this.tekst, {required this.styl});

  final String tekst;
  final TextStyle? styl;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(16, 16, 16, 4),
      child: Text(tekst, style: styl),
    );
  }
}
```

</details>

Plik importuje `intl` z `hide TextDirection`. Bez tego nie skompiluje się żaden kod, który używa `TextDirection.rtl`, o czym więcej w sekcji 7. Uruchom ekran po arabsku:

```console
$ flutter run -d chrome -t lib/m1_5/rtl.dart --dart-define=JEZYK=ar
```

![Ekran „من اليمين إلى اليسار” po arabsku: tytuł na środku, nagłówki sekcji przy prawej krawędzi; sześć zdarzeń „أضافت Ala …” z awatarem „A” przy prawej krawędzi, licznikiem 0, 1, 2, 3, 11, 100 w lewym górnym rogu awatara, paskiem przy prawej krawędzi i strzałką skierowaną w lewo przy lewej krawędzi; pierwszy pasek układu z tekstem przyklejonym do prawej krawędzi, drugi odsunięty od niej; ikony arrow_forward, send i help odwrócone](img/m1_5_rtl_ar.png)

Wszystko, co logiczne, stoi w lustrzanym odbiciu: awatary i pasek z prawej, licznik w lewym górnym rogu awatara, strzałki skierowane w lewo. Pierwszy pasek układu pokazuje błąd: odstęp 48 pikseli został z lewej, a tekst dotyka prawej krawędzi. Ten sam ekran po polsku (`--dart-define=JEZYK=pl --dart-define=MOTYW=ciemny`):

![Ten sam ekran po polsku w ciemnym motywie: zdarzenia „Ala dodała 0 zadań”, „Ala dodała jedno zadanie”, „Ala dodała 2 zadania”, „Ala dodała 3 zadania”, „Ala dodała 11 zadań”, „Ala dodała 100 zadań” z awatarem z lewej, licznikiem w prawym górnym rogu i strzałką w prawo; oba paski układu wyglądają tak samo](img/m1_5_rtl_pl_ciemny.png)

Po polsku oba paski są identyczne. Błąd odstępu fizycznego widać tylko w języku od prawej do lewej, dlatego warto mieć test na arabskim (sekcja 9).

## 5. Ikony kierunkowe

Strzałka „dalej” po arabsku powinna wskazywać w lewo, bo tam jest „dalej” w czytaniu. Ikona „pomoc” też: arabski znak zapytania „؟” jest lustrzanym odbiciem łacińskiego. Ikona „wyloguj” już nie musi, bo drzwi i strzałka symbolizują wyjście, a nie kierunek czytania.

Flutter rozwiązuje to w danych ikony. `IconData` ma pole `matchTextDirection`, a widget `Icon` przy `TextDirection.rtl` rysuje taką ikonę w `Transform` ze skalą −1 w poziomie (`flutter/lib/src/widgets/icon.dart`). W `material_ui/lib/src/icons.dart` pole jest ustawione m.in. dla `arrow_back`, `arrow_forward`, `chevron_right`, `send`, `help`, `list`, `undo` i `redo`, a nie ma go `logout`. Sekcja „Ikony” ekranu pokazuje to dla czterech ikon (zrzut w sekcji 6).

`BackButton` w `AppBar` wybiera ikonę według platformy: na webie zawsze `Icons.arrow_back`, na Linuksie też `arrow_back`, a na macOS `arrow_back_ios_new_rounded` (`action_buttons.dart`). Obie ikony mają `matchTextDirection: true`, więc przycisk powrotu odwraca się sam.

Gdy potrzebujesz ikony, której zestaw nie odwraca, a w twojej aplikacji powinna się odwracać, masz dwa wyjścia: własny `IconData(…, matchTextDirection: true)` albo `Transform.flip(flipX: Directionality.of(context) == TextDirection.rtl, …)` wokół dowolnego widgetu, np. obrazka. Nie rób tego z ikoną, która odwraca się sama (ćwiczenie 2).

## 6. Cyfry

W świecie arabskim używa się dwóch zestawów cyfr: łacińskich (0123456789, w krajach Maghrebu i w wielu aplikacjach także na Bliskim Wschodzie) i arabskich wschodnich (٠١٢٣٤٥٦٧٨٩, np. w Egipcie). O tym, które pokaże aplikacja, decydują dane formatów, a te w aplikacji Fluttera pochodzą z dwóch różnych miejsc.

**`intl` sam w sobie.** `NumberFormat` korzysta z `intl/lib/number_symbols_data.dart`. Dla `ar` jest tam `ZERO_DIGIT: '0'`, czyli cyfry łacińskie, a dla `ar_EG` `ZERO_DIGIT: '٠'`, czyli arabskie. Dla `ar_SA` czy `ar_AE` danych nie ma, więc `intl` cofa się do `ar` (tak samo jak `en_PL` do `en` w module 1.3). Daty z danymi `intl` (`initializeDateFormatting` z `package:intl/date_symbol_data_local.dart`) zachowują się tak samo.

**Dane dat Fluttera.** W aplikacji danych dat nie wczytujesz sam. Robi to delegat `material_ui`: przy pierwszym wczytaniu wywołuje `loadDateIntlDataIfNotLoaded`, a ta wpisuje do `intl` dane z `flutter_localizations/lib/src/l10n/generated_date_localizations.dart` (przez `initializeDateFormattingCustom`, które nadpisuje istniejące dane). W tych danych `ar` ma `ZERODIGIT: '٠'`. Efekt:

| W aplikacji po arabsku | Wynik |
|---|---|
| `MaterialLocalizations.formatFullDate` | الخميس، ٢٤ ديسمبر ٢٠٢٦ |
| `DateFormat.yMMMMd('ar')` | ٢٤ ديسمبر ٢٠٢٦ |
| `NumberFormat.decimalPattern('ar')` | 1,234.5 |
| `DateFormat.yMMMMd('ar')..useNativeDigits = false` | 24 ديسمبر 2026 |
| `NumberFormat.decimalPattern('ar_EG')` | ١٬٢٣٤٫٥ |

Daty mają cyfry arabskie, a liczby łacińskie. Na dole ekranu widać to w jednym wierszu: „1,234,567.89 · ٢٤ ديسمبر ٢٠٢٦”.

![Dolna część ekranu po arabsku: ikony arrow_forward, send i help odwrócone, logout bez zmian; zdanie z nazwą projektu wstawioną wprost, z plusami przed literą C, i zdanie z nazwą w izolacji, z poprawnym C++; cyfry: wiersz ar z liczbą 1,234,567.89 cyframi łacińskimi i datą ٢٤ ديسمبر ٢٠٢٦ cyframi arabskimi, wiersz ar_EG w całości cyframi arabskimi](img/m1_5_rtl_ar_dol.png)

Wybierz jeden zestaw dla całej aplikacji i stosuj go konsekwentnie: cyfry łacińskie przez `useNativeDigits = false` dla dat (albo dla wszystkich nowych formatów `DateFormat.useNativeDigitsByDefaultFor('ar', false)`), cyfry arabskie dla liczb przez wariant z takimi danymi, np. `ar_EG`.

> **Pułapka:** test, który sam woła `initializeDateFormatting()` z `intl`, może zobaczyć inne cyfry niż aplikacja. Po takim wywołaniu w `setUpAll` `MaterialLocalizations.formatCompactDate` daje `24/12/2026` cyframi łacińskimi, a bez niego `٢٤/١٢/٢٠٢٦`. Testy widgetów aplikacji pisz tak, jak działa aplikacja: bez własnej inicjalizacji danych dat.

Formaty arabskie zawierają też niewidoczne znaki kierunku: `DateFormat.yMd('ar')` wstawia znak RLM (U+200F) za dniem i miesiącem, a `percentPattern` otacza `%` znakami LRM (U+200E). Na ekranie ich nie widać, ale `find.text` w teście ich wymaga. Zapisuj je w kodzie jako `\u200F`, nie jako wklejony znak: analizator ostrzega przed znakami sterującymi kierunkiem w literałach (`text_direction_code_point_in_literal`: „The Unicode code point 'U+2068' changes the appearance of text from how it's interpreted by the compiler.”), bo w edytorze mogą zmienić wygląd kodu.

## 7. Tekst mieszany

Zdanie arabskie z łacińską nazwą projektu to tekst w dwóch kierunkach naraz. Kolejność wyświetlania ustala **algorytm dwukierunkowy Unicode** (UAX #9). W uproszczeniu: litery mają kierunek mocny (łacińskie od lewej, arabskie od prawej), cyfry słaby, a spacje i interpunkcja (`+`, `!`, nawiasy) żadnego. Znak bez kierunku przyjmuje kierunek sąsiadów, a gdy sąsiedzi się różnią, kierunek akapitu.

Weź projekt o nazwie `C++` w zdaniu „أغلقت Ala المشروع C++” („Ala zamknęła projekt C++”). Litera `C` jest łacińska, ale plusy stoją między nią a końcem akapitu, który ma kierunek od prawej do lewej. Algorytm przypisuje je więc do arabskiej części zdania i rysuje po lewej stronie litery: czytelnik widzi „++C”. Tak samo samo słowo „Ala!” w akapicie od prawej do lewej wygląda jak „!Ala”. W teście sprawdzisz to na `TextPainter`, porównując poziome położenie znaków.

### Izolacja kierunku

Rozwiązaniem jest powiedzieć algorytmowi, gdzie zaczyna się i kończy wstawiony fragment. Unicode ma do tego znaki **izolacji**: FSI (U+2068, „first strong isolate”) otwiera fragment, którego kierunek wynika z jego pierwszej mocnej litery, a PDI (U+2069) go zamyka. Fragment w izolacji układa się sam w sobie i dla reszty zdania jest jednym znakiem bez kierunku. To cała treść pliku `lib/m1_5/izolacja.dart`, potrzebnego już w sekcji 4:

```dart
// plik: lib/m1_5/izolacja.dart
/// Otacza tekst znakami izolacji kierunku: FSI (U+2068) i PDI (U+2069).
/// Kierunek środka wynika z jego pierwszej mocnej litery, a znaki
/// interpunkcyjne nie „przeciekają” do zdania wokół. Używaj dla danych
/// wstawianych do tłumaczeń: imion, nazw projektów, adresów.
String izoluj(String tekst) => '\u2068$tekst\u2069';
```

Izoluj **dane**, które wstawiasz do tłumaczeń (imiona, nazwy projektów, adresy e-mail, numery), a nie same tłumaczenia. To kod wstawia dane, więc to kod wie, że pochodzą od użytkownika. Ekran z sekcji 4 izoluje imię w liczbie mnogiej, a w sekcji „Tekst mieszany” pokazuje to samo zdanie bez izolacji i z nią:

```dart nocheck
              l10n.arbZamknalProjekt(
                izoluj(ala.imie),
                ala.rodzaj.name,
                izoluj(projektPrzykladowy),
              ),
```

Na zrzucie z sekcji 6 pierwsze zdanie kończy się „++C”, drugie poprawnie „C++”. Po polsku izolacja niczego nie zmienia na ekranie, ale jest w tekście: test musi jej szukać (`find.text('\u2068Ala\u2069 dodała 11 zadań')`), a `'Ala dodała 11 zadań'` już nie znajdzie.

### Pomocnicy z `intl`

Pakiet `intl` ma klasy `Bidi` i `BidiFormatter` (`intl/lib/src/intl/bidi.dart`, `bidi_formatter.dart`):

- `Bidi.isRtlLanguage('ar')` mówi, czy język pisze się od prawej do lewej,
- `Bidi.estimateDirectionOfText(tekst)` zgaduje kierunek tekstu z przewagi słów: jeśli słowa arabskie (albo hebrajskie) stanowią ponad 40% słów z mocnym kierunkiem, wynik to `RTL`; cyfry liczą się jako słabo łacińskie,
- `BidiFormatter.RTL().wrapWithUnicode('C++')` otacza tekst starszymi znakami **osadzenia** (LRE U+202A … PDF U+202C) i dokłada znak RLM. Dla `C++` działa tak samo jak izolacja, ale osadzenie nie odcina fragmentu od otoczenia tak szczelnie jak izolacja, dlatego standard Unicode od wersji 6.3 zaleca izolację.

> **Pułapka:** `package:intl/intl.dart` eksportuje własną klasę `TextDirection` (z wartościami `LTR`, `RTL`, `UNKNOWN`), a `material_ui` przez `dart:ui` klasę Fluttera o tej samej nazwie. Dart nie zgłasza konfliktu: gdy ta sama nazwa pochodzi z biblioteki systemowej `dart:` i z pakietu, wygrywa pakiet. Plik z oboma importami dostaje więc po cichu klasę z `intl`. Pierwsze `TextDirection.ltr` kończy się wtedy błędem `The getter 'ltr' isn't defined for the type 'TextDirection'.`, a przypisanie `Directionality.of(context)` do zmiennej typu `TextDirection` błędem `A value of type 'TextDirection (where TextDirection is defined in …/sky_engine/lib/ui/text.dart)' can't be assigned to a variable of type 'TextDirection (where TextDirection is defined in …/intl-0.20.3/lib/src/intl/text_direction.dart)'.` Importuj `intl` z `hide TextDirection` albo z przedrostkiem (`as intl`), jak w ćwiczeniu 3.

## 8. Czcionki z arabskimi znakami

Litery arabskie trzeba czymś narysować, a domyślna czcionka Materiala (Roboto) ich nie ma. Co się wtedy dzieje, zależy od miejsca uruchomienia:

- **Web.** Silnik webowy nie widzi czcionek systemu. Gdy w tekście jest znak, którego nie ma w żadnej wczytanej czcionce, pobiera czcionkę zapasową z listy w `font_fallback_data.dart` (dla arabskiego `Noto Sans Arabic`) spod adresu `fontFallbackBaseUrl`, domyślnie `https://fonts.gstatic.com/s/` (`configuration.dart`). Zrzuty tego modułu powstały właśnie tak. Aplikacja bez dostępu do internetu (np. w sieci firmowej) potrzebuje własnego adresu w konfiguracji silnika albo czcionki dołączonej jako asset i podanej w motywie.
- **Desktop.** Silnik prosi system o czcionkę z brakującymi znakami, więc wynik zależy od czcionek zainstalowanych w systemie. macOS ma czcionki arabskie w standardzie. Na Linuksie dobiera je fontconfig. Nawet w kontenerze z minimalnym Debianem bookworm linuksowy build tego przykładu wyświetla arabski poprawnie, choć jedyną czcionką z arabskimi znakami jest tam DejaVu Sans (`fc-list :lang=ar family`). Jeśli to polecenie nic nie wypisuje, arabskie litery nie mają czym się narysować. Pomoże wtedy pakiet z czcionką arabską (np. `fonts-noto-core` w Debianie) albo czcionka dołączona do aplikacji jako asset.
- **Testy widgetów.** Testy rysują tekst czcionką testową, a nie czcionką aplikacji. Dla testów w tym module to bez znaczenia, bo sprawdzają teksty i położenie, a nie piksele. Ma znaczenie dla testów porównujących obrazy, którymi zajmie się [moduł 2.7](../02-motywy/07-golden.md).

## 9. Testy na arabskim

Błędów układu nie widać po polsku, więc ekran trzeba sprawdzić po arabsku. Test uruchamia ekran z `localesTestValue = [Locale('ar')]` i sprawdza położenie: awatar ma środek przy prawej krawędzi, strzałka przy lewej, a `chevron_right` jest odbita.

```dart nocheck
    // Awatar przy prawej krawędzi, strzałka przy lewej.
    final awatar = tester.getCenter(find.byType(CircleAvatar).first);
    final strzalka = tester.getCenter(find.byIcon(Icons.chevron_right).first);
    expect(awatar.dx, greaterThan(700));
    expect(strzalka.dx, lessThan(100));
```

Drugi test mierzy prawą krawędź obu tekstów z sekcji „Układ”: odstęp logiczny odsuwa tekst o 48 pikseli od prawej krawędzi, fizyczny nie. Taki test złapie fizyczny odstęp w miejscu, które mierzy. Pozostałych `left` i `right` szukaj w kodzie albo na zrzucie ekranu po arabsku.

```console
$ flutter test -j 2 test/m1_5
…
00:01 +25: All tests passed!
```

Pozostałe testy sprawdzają regułę liczby mnogiej, kolejność znaków w tekście mieszanym, podgląd z modułu 1.4 oraz cyfry: osobno w danych `intl` i w działającej aplikacji.

## Ćwiczenia

### Ćwiczenie 1: Kategorie (Przewidź wynik)

Którą kategorię liczby mnogiej `intl` wybierze po arabsku dla 2, 102, 103 i 1,5? Którą formę rzeczownika „مهمة” zobaczysz w `arbDodalZadania` dla każdej z nich?

<details>
<summary>Odpowiedź</summary>

2 to `two` (forma podwójna „مهمتين”, bez cyfry). 102 to `other`: reszta z dzielenia przez 100 to 2, ale kategoria `two` dotyczy tylko samej liczby 2, a reszty od 0 do 2 nie należą ani do `few`, ani do `many` („102 مهمة”). 103 to `few`, bo 103 % 100 = 3 („103 مهام”). 1,5 to `other`, bo żaden warunek nie dotyczy ułamków.

</details>

### Ćwiczenie 2: Strzałka w złą stronę (Znajdź błąd)

Ktoś przeczytał, że ikony trzeba odwracać w arabskim, i napisał:

```dart nocheck
    // ❌ Icons.arrow_forward odwraca się sama: tu odwraca się dwa razy.
    return Transform.flip(
      flipX: Directionality.of(context) == TextDirection.rtl,
      child: const Icon(Icons.arrow_forward),
    );
```

Po polsku strzałka wskazuje w prawo. Gdzie wskazuje po arabsku i dlaczego?

<details>
<summary>Odpowiedź</summary>

W prawo, czyli źle. `Icons.arrow_forward` ma `matchTextDirection: true`, więc `Icon` już ją odbija. `Transform.flip` odbija ją drugi raz i dwa odbicia dają obraz wyjściowy: w drzewie są dwa `Transform` ze skalą −1. Poprawka: usuń `Transform.flip`. Przed ręcznym odbijaniem sprawdź pole `matchTextDirection` ikony.

</details>

### Ćwiczenie 3: Kierunek notatki (Zadanie)

Pole notatki do dziennika ma kierunek języka aplikacji. Użytkownik polskiej aplikacji, który wpisze notatkę po arabsku, zobaczy ją wyrównaną do lewej. Napisz w `lib/m1_5/cwiczenie_kierunek.dart` funkcję `TextDirection kierunekWpisu(String tekst, TextDirection domyslny)`, która zwraca kierunek według treści tekstu (do użycia w `TextField(textDirection: …)`), a dla tekstu bez liter i cyfr zwraca `domyslny`.

<details>
<summary>Rozwiązanie referencyjne</summary>

```dart
// plik: lib/m1_5/cwiczenie_kierunek.dart
import 'package:intl/intl.dart' as intl;
import 'package:material_ui/material_ui.dart';

/// Kierunek akapitu dla tekstu wpisanego przez użytkownika: według słów
/// tekstu, a nie według języka aplikacji. Tekst bez liter i cyfr: [domyslny].
TextDirection kierunekWpisu(String tekst, TextDirection domyslny) {
  if (tekst.trim().isEmpty) return domyslny;
  return switch (intl.Bidi.estimateDirectionOfText(tekst)) {
    intl.TextDirection.RTL => TextDirection.rtl,
    intl.TextDirection.LTR => TextDirection.ltr,
    _ => domyslny,
  };
}
```

`intl` jest importowany z przedrostkiem, więc `TextDirection` bez przedrostka to klasa Fluttera, a `intl.TextDirection` klasa z `intl`. `switch` tłumaczy jedną na drugą, a `UNKNOWN` (tekst bez liter i cyfr) daje kierunek domyślny. Pamiętaj, że `estimateDirectionOfText` liczy słowa: „Spotkanie اجتماع الساعة” to dwa słowa arabskie na trzy, więc `rtl`, a same cyfry („10 20”) to `ltr`. W ekranie wywołasz funkcję z tekstem kontrolera, w `ValueListenableBuilder` nasłuchującym na kontroler.

</details>

## Ściągawka

| Pojęcie / API | Co robi | Uwagi |
|---|---|---|
| `app_ar.arb` | trzeci język | wszystkie klucze; brakujące dostają tekst szablonu (polski) |
| `preferred-supported-locales: [en]` | `en, ar, pl` zamiast `ar, en, pl` | język zapasowy zostaje angielski |
| kategorie `ar` | `zero`, `one`, `two`, `few` (3–10), `many` (11–99), `other` | liczone od `n % 100`; ułamki: `other` |
| `Directionality.of(context)` | kierunek pisma | ustawia go `Localizations` z `WidgetsLocalizations` |
| `EdgeInsetsDirectional`, `fromSTEB` | odstępy od początku i końca | zamiast `EdgeInsets.only(left:)`, `fromLTRB` |
| `AlignmentDirectional.centerStart` | wyrównanie do początku | zamiast `Alignment.centerLeft` |
| `PositionedDirectional(start:, end:)` | położenie w `Stack` | zamiast `Positioned(left:)` |
| `BorderDirectional`, `BorderRadiusDirectional` | krawędzie i zaokrąglenia | zamiast `Border(left:)`, `BorderRadius.only(topLeft:)` |
| `IconData.matchTextDirection` | ikona odbita w `rtl` | `arrow_*`, `chevron_*`, `send`, `help`; nie `logout` |
| `Transform.flip(flipX: …)` | ręczne odbicie | nie dla ikon z `matchTextDirection` |
| `NumberFormat('ar')` / `('ar_EG')` | cyfry łacińskie / arabskie | `ar_SA` itd.: jak `ar` |
| `DateFormat('ar')` w aplikacji | cyfry arabskie | dane dat z `flutter_localizations`; `useNativeDigits = false` |
| `izoluj` (FSI U+2068 … PDI U+2069) | fragment z własnym kierunkiem | dla danych wstawianych do tłumaczeń |
| `Bidi.estimateDirectionOfText` | kierunek z przewagi słów | próg 40%, cyfry słabo `LTR` |
| `BidiFormatter.wrapWithUnicode` | osadzenie LRE/RLE … PDF + znak | starszy mechanizm niż izolacja |
| `import 'package:intl/intl.dart' hide TextDirection;` | `TextDirection` z Fluttera | inaczej wygrywa klasa z `intl` |
| `\u200F`, `\u2068` w literałach | niewidoczne znaki zapisane jawnie | wklejone: ostrzeżenie analizatora |
| czcionka na webie | `Noto Sans Arabic` z `fontFallbackBaseUrl` | bez internetu: własny adres albo asset |

## Podsumowanie

1. Plik `app_ar.arb` musi mieć wszystkie klucze, bo brakujące dostają tekst polskiego szablonu. Tłumacz może zmienić szyk i strukturę komunikatu, zachowując parametry.
2. Dodanie języka zmienia wspólne miejsca: `supportedLocales` (test z modułu 1.1 to wychwycił), komunikaty z `select` po kodzie języka (`przelaczJezyk`) i wszystkie ekrany, które budują listy z `supportedLocales`.
3. Arabski ma sześć kategorii liczby mnogiej, liczonych od reszty z dzielenia przez 100. Ułamki trafiają do `other`.
4. `Localizations` ustawia `Directionality`, a widgety układają się według niego. Odwraca się wszystko, co logiczne (`start`, `end`), nic, co fizyczne (`left`, `right`). Błędy widać tylko w języku od prawej do lewej, więc testuj układ po arabsku.
5. Ikony z `matchTextDirection` odwracają się same, w tym przycisk powrotu. Ręcznie odwracaj tylko pozostałe.
6. `intl` daje dla `ar` cyfry łacińskie, ale w aplikacji Fluttera dane dat pochodzą z `flutter_localizations` i mają cyfry arabskie. Wybierz jeden zestaw i ustaw go jawnie.
7. Dane wstawiane do tłumaczeń otaczaj znakami izolacji FSI…PDI, bo interpunkcja na granicy kierunków przyjmuje kierunek akapitu („C++” staje się „++C”). Uważaj na `TextDirection` z `intl`, który po cichu zasłania klasę Fluttera.

<!-- nawigacja -->

---

**Poprzedni moduł:** [1.4 Przełączanie języka w trakcie działania](04-przelaczanie.md) · **Następny moduł:** [1.6 Języki na webie](06-web.md) · [Spis treści](../../README.md#część-3-języki-i-motywy)
