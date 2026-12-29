#include "statystyki.h"

#include <stdbool.h>

// Biały znak spoza ASCII, jak \s w wyrażeniach regularnych Darta.
static bool bialy_unicode(uint32_t znak) {
  return znak == 0xA0 || znak == 0x1680 || (znak >= 0x2000 && znak <= 0x200A) ||
         znak == 0x2028 || znak == 0x2029 || znak == 0x202F ||
         znak == 0x205F || znak == 0x3000 || znak == 0xFEFF;
}

Statystyki statystyki_policz(const uint8_t* tekst, size_t dlugosc) {
  Statystyki wynik = {0, 1};
  bool w_slowie = false;
  size_t i = 0;
  while (i < dlugosc) {
    uint8_t b = tekst[i];
    bool bialy;
    if (b < 0x80) {
      // ASCII: spacja, \t, \n, \v, \f, \r.
      bialy = b == ' ' || (b >= '\t' && b <= '\r');
      if (b == '\n') wynik.linie++;
      i++;
    } else {
      // Znak wielobajtowy: długość z pierwszego bajtu, potem kod znaku.
      int n = b >= 0xF0 ? 4 : b >= 0xE0 ? 3 : b >= 0xC0 ? 2 : 1;
      uint32_t znak = n == 2 ? b & 0x1F : n == 3 ? b & 0x0F : b & 0x07;
      for (int k = 1; k < n && i + k < dlugosc; k++) {
        znak = znak << 6 | (tekst[i + k] & 0x3F);
      }
      bialy = n > 1 && bialy_unicode(znak);
      i += n;
    }
    if (!bialy && !w_slowie) wynik.slowa++;
    w_slowie = !bialy;
  }
  return wynik;
}
