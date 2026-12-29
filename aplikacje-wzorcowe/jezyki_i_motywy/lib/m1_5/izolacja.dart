/// Otacza tekst znakami izolacji kierunku: FSI (U+2068) i PDI (U+2069).
/// Kierunek środka wynika z jego pierwszej mocnej litery, a znaki
/// interpunkcyjne nie „przeciekają” do zdania wokół. Używaj dla danych
/// wstawianych do tłumaczeń: imion, nazw projektów, adresów.
String izoluj(String tekst) => '\u2068$tekst\u2069';
