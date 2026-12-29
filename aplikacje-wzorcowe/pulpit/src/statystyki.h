#ifndef PULPIT_STATYSTYKI_H_
#define PULPIT_STATYSTYKI_H_

#include <stddef.h>
#include <stdint.h>

// Wynik liczenia (moduł 3.2). Pola int64_t, bo Dart ma 64-bitowy int.
typedef struct {
  int64_t slowa;  // ciągi znaków bez białych znaków
  int64_t linie;  // liczba '\n' plus jeden
} Statystyki;

// Liczy słowa i linie tekstu w UTF-8 o długości `dlugosc` bajtów.
// Białe znaki jak w RegExp(r'\s+') w Darcie. Nie zapamiętuje wskaźnika.
Statystyki statystyki_policz(const uint8_t* tekst, size_t dlugosc);

#endif  // PULPIT_STATYSTYKI_H_
