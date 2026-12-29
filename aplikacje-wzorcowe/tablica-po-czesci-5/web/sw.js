// Service worker tablicy (web 4.1, strategia z modułu 3.2). Rejestruje go
// lib/web/przegladarka_web.dart. Zasady:
// - adresy aplikacji (bez kropki w ostatnim segmencie) i pliki bez skrótu:
//   najpierw sieć, a bez sieci kopia z pamięci;
// - pliki ze skrótem w nazwie (--web-content-hash): najpierw pamięć,
//   bo pod tą nazwą zawartość nigdy się nie zmieni;
// - API (/api/ przez serwer z tool/serwer.dart) zawsze bez service workera:
//   dane bez sieci daje kopia w drift, a odpowiedzi z tokenem nie trafiają
//   do pamięci.
const PAMIEC = 'tablica';
const ZE_SKROTEM = /\.[0-9a-f]{8}(\.\w+)?$/;
const API = '/api/'; // TaskboardApi: zawsze od korzenia serwera

self.addEventListener('install', () => self.skipWaiting());
self.addEventListener('activate', (zdarzenie) =>
  zdarzenie.waitUntil(self.clients.claim()));

// Pierwsza wizyta: strona pobrała pliki, zanim service worker zaczął działać,
// więc przysyła ich listę (lib/web/przegladarka_web.dart), a on zapisuje je
// w pamięci.
self.addEventListener('message', (zdarzenie) =>
  zdarzenie.waitUntil(caches.open(PAMIEC).then((pamiec) => pamiec.addAll(zdarzenie.data))));

self.addEventListener('fetch', (zdarzenie) => {
  const zapytanie = zdarzenie.request;
  const adres = new URL(zapytanie.url);
  if (zapytanie.method !== 'GET' || adres.origin !== self.location.origin ||
      adres.pathname.startsWith(API)) {
    return; // przeglądarka obsłuży je sama, bez service workera
  }
  if (zapytanie.mode === 'navigate' && !adres.pathname.split('/').pop().includes('.')) {
    // Każdy adres aplikacji dostaje ten sam index.html, więc jedna kopia.
    zdarzenie.respondWith(najpierwSiec(zapytanie, self.registration.scope));
    zdarzenie.waitUntil(uzupelnij());
  } else if (ZE_SKROTEM.test(adres.pathname)) {
    zdarzenie.respondWith(najpierwPamiec(zapytanie));
  } else {
    zdarzenie.respondWith(najpierwSiec(zapytanie, zapytanie));
  }
});

async function najpierwSiec(zapytanie, klucz) {
  const pamiec = await caches.open(PAMIEC);
  try {
    const odpowiedz = await fetch(zapytanie);
    if (odpowiedz.ok) await pamiec.put(klucz, odpowiedz.clone());
    return odpowiedz;
  } catch (blad) {
    return (await pamiec.match(klucz)) ?? Response.error();
  }
}

async function najpierwPamiec(zapytanie) {
  const pamiec = await caches.open(PAMIEC);
  const zapisana = await pamiec.match(zapytanie);
  if (zapisana) return zapisana;
  const odpowiedz = await fetch(zapytanie);
  if (odpowiedz.ok) await pamiec.put(zapytanie, odpowiedz.clone());
  return odpowiedz;
}

// Dopisuje do pamięci pliki obecnej wersji, których jeszcze nie ma
// (np. czcionki, których aplikacja nie użyła), i usuwa pliki ze skrótem
// z poprzednich wersji. Lista pochodzi z precache_manifest.json.
async function uzupelnij() {
  let lista;
  try {
    const odpowiedz = await fetch('precache_manifest.json', { cache: 'no-cache' });
    if (!odpowiedz.ok) return; // build bez --web-content-hash
    lista = await odpowiedz.json();
  } catch (blad) {
    return; // bez sieci nie ma czego uzupełniać
  }
  const pamiec = await caches.open(PAMIEC);
  const obecne = new Set(
    lista.entries
      .filter((wpis) => wpis.urlHashed)
      .map((wpis) => new URL(wpis.url, self.registration.scope).href));
  for (const zapytanie of await pamiec.keys()) {
    if (ZE_SKROTEM.test(new URL(zapytanie.url).pathname) && !obecne.has(zapytanie.url)) {
      await pamiec.delete(zapytanie);
    }
  }
  for (const adres of obecne) {
    if (!(await pamiec.match(adres))) await pamiec.add(adres);
  }
}
