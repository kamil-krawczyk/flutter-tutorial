{{flutter_js}}
{{flutter_build_config}}

// Wariant buildu można wybrać w adresie strony:
//   ?renderer=canvaskit  JavaScript (dart2js + CanvasKit)
//   ?renderer=skwasm     WebAssembly (dart2wasm + Skwasm)
// Bez parametru loader bierze pierwszy wariant z listy builds,
// który ta przeglądarka obsłuży.
const renderer = new URLSearchParams(window.location.search).get('renderer');

// Strona, która osadza aplikację (moduł 2.2), może przed tym skryptem
// ustawić window.osadzenie = { config: {...}, poStarcie(app) {...} }.
// index.html tego nie robi, więc dla niego nic się nie zmienia.
const osadzenie = window.osadzenie ?? {};
const config = {
  renderer: renderer ?? undefined,
  // Konsola wyjaśni, dlaczego loader pominął wcześniejsze warianty.
  verboseBuildSelection: true,
  ...osadzenie.config,
};

// Ekran ładowania z index.html (moduł 3.1). Strony osadzające go nie mają,
// więc każdy krok sprawdza, czy elementy istnieją.
const teksty = JSON.parse(
  document.getElementById('teksty-ladowania')?.textContent ?? '{}',
);
// Język jak w aplikacji (lib/wspolne/wybor_jezyka.dart): pierwszy znany
// z listy języków przeglądarki, a gdy żaden nie pasuje, angielski.
const jezyk =
  navigator.languages.map((j) => j.split('-')[0]).find((j) => j in teksty) ??
  'en';
const pokazEtap = (etap) => {
  const akapit = document.getElementById('ladowanie-tekst');
  if (akapit && teksty[jezyk]) {
    akapit.textContent = teksty[jezyk][etap];
    akapit.lang = jezyk;
  }
};
pokazEtap('pobieranie');
// Silnik wysyła to zdarzenie, gdy narysuje pierwszą klatkę.
window.addEventListener(
  'flutter-first-frame',
  () => document.getElementById('ladowanie')?.remove(),
  { once: true },
);

_flutter.loader.load({
  config,
  onEntrypointLoaded: async (engineInitializer) => {
    // Program pobrany; teraz start silnika i aplikacji.
    pokazEtap('start');
    const appRunner = await engineInitializer.initializeEngine(config);
    const app = await appRunner.runApp();
    osadzenie.poStarcie?.(app);
  },
});
